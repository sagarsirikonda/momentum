import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/routine_model.dart';
import '../models/task_model.dart';
import '../models/user_settings_model.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();

  static const _tasksChannelId = 'tasks_channel';
  // v2: channel recreated with Importance.high (original was defaultImportance,
  // which Android caches and ignores code-level importance overrides).
  static const _routinesChannelId = 'routines_channel_v2';
  static const _recoveryChannelId = 'recovery_channel';

  Future<void> init() async {
    tz_data.initializeTimeZones();
    final tzName = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(tzName));

    const android = AndroidInitializationSettings('@drawable/notification_icon');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: darwin),
    );

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        _tasksChannelId,
        'Task Reminders',
        description: 'Reminders for scheduled tasks',
        importance: Importance.high,
      ),
    );
    // Delete the old low-importance channel so it doesn't linger in settings.
    await androidPlugin?.deleteNotificationChannel('routines_channel');
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        _routinesChannelId,
        'Routine Reminders',
        description: 'Reminders for routine time windows',
        importance: Importance.high,
      ),
    );
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        _recoveryChannelId,
        'Recovery Alerts',
        description: 'Alerts for tasks nearing their recovery deadline',
        importance: Importance.high,
      ),
    );
  }

  Future<bool> requestPermission() async {
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      return await androidPlugin.requestNotificationsPermission() ?? false;
    }
    final darwinPlugin = _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    if (darwinPlugin != null) {
      return await darwinPlugin.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return false;
  }

  /// Called every time the app opens (after daily reset check).
  /// Reschedules routine reminders and shows immediate recovery alerts.
  Future<void> scheduleOnAppOpen({
    required UserSettings settings,
    required List<RoutineModel> routines,
    required List<TaskModel> carriedTasks,
  }) async {
    if (!settings.notificationsEnabled) return;

    if (settings.routineReminders) {
      for (final routine in routines) {
        await _plugin.cancel(_routineIdFor(routine.id));
        await scheduleRoutineReminder(routine, settings);
      }
    }

    if (settings.recoveryNotifications) {
      for (final task in carriedTasks) {
        if ((task.carriedDays ?? 1) >= 1) {
          await _showRecoveryAlert(task);
        }
      }
    }
  }

  /// Returns null on success, or an error string if scheduling failed.
  /// Returns empty string for expected no-ops (settings off, time passed).
  Future<String?> scheduleTaskReminder(
      TaskModel task, UserSettings settings) async {
    if (!settings.notificationsEnabled || !settings.taskReminders) return '';
    final reminderAt = task.reminderAt;
    if (reminderAt == null || reminderAt.isBefore(DateTime.now())) return '';

    // Respect active days preference
    if (!settings.notificationDays.contains(reminderAt.weekday)) return '';

    // Respect active hours window (supports cross-midnight ranges)
    final reminderMinutes = reminderAt.hour * 60 + reminderAt.minute;
    final windowStart = settings.notificationStartHour * 60 + settings.notificationStartMinute;
    final windowEnd = settings.notificationEndHour * 60 + settings.notificationEndMinute;
    if (!_inWindow(reminderMinutes, windowStart, windowEnd)) return '';

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    final canExact =
        await androidPlugin?.canScheduleExactNotifications() ?? true;

    final (title, body) = _taskMessage(task.title, settings.notificationTone);
    try {
      await _plugin.zonedSchedule(
        _idFor(task.id),
        title,
        body,
        tz.TZDateTime.from(reminderAt, tz.local),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _tasksChannelId,
            'Task Reminders',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: canExact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  /// Opens the system Alarms & Reminders settings page so the user can grant
  /// exact alarm permission (Android 12+).
  Future<void> openExactAlarmSettings() async {
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestExactAlarmsPermission();
  }

  Future<bool> isPermissionGranted() async {
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    return await androidPlugin?.areNotificationsEnabled() ?? true;
  }

  Future<void> cancelTaskReminder(String taskId) async {
    await _plugin.cancel(_idFor(taskId));
  }

  Future<void> cancelRoutineReminder(String routineId) async {
    await _plugin.cancel(_routineIdFor(routineId));
  }

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  Future<void> scheduleRoutineReminder(
      RoutineModel routine, UserSettings settings) async {
    final plannedStart = routine.plannedStart;
    if (plannedStart == null) return;

    final next = _nextOccurrence(
      hour: plannedStart.hour,
      minute: plannedStart.minute,
      allowedDays: settings.notificationDays,
      startHour: settings.notificationStartHour,
      startMinute: settings.notificationStartMinute,
      endHour: settings.notificationEndHour,
      endMinute: settings.notificationEndMinute,
    );
    if (next == null) return;

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    final canExact =
        await androidPlugin?.canScheduleExactNotifications() ?? true;

    final (title, body) =
        _routineMessage(routine.name, settings.notificationTone);
    try {
      await _plugin.zonedSchedule(
        _routineIdFor(routine.id),
        title,
        body,
        tz.TZDateTime.from(next, tz.local),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _routinesChannelId,
            'Routine Reminders',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: canExact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {}
  }

  Future<void> _showRecoveryAlert(TaskModel task) async {
    final days = task.carriedDays ?? 1;
    final remaining = (3 - days).clamp(0, 3);
    final body = remaining == 0
        ? 'Last chance to complete "${task.title}" — expires today'
        : '$remaining ${remaining == 1 ? 'day' : 'days'} left to complete "${task.title}"';

    await _plugin.show(
      _recoveryIdFor(task.id),
      'Pending task expiring',
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _recoveryChannelId,
          'Recovery Alerts',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  // Returns true if [minutes] falls within [windowStart, windowEnd).
  // Handles cross-midnight ranges (e.g. 06:30–00:30) where end < start.
  bool _inWindow(int minutes, int windowStart, int windowEnd) {
    if (windowEnd > windowStart) {
      return minutes >= windowStart && minutes < windowEnd;
    } else {
      // Cross-midnight: valid if after start OR before end
      return minutes >= windowStart || minutes < windowEnd;
    }
  }

  // Find the next datetime (within 7 days) at [hour:minute] on an allowed
  // weekday that falls within the user's notification window.
  DateTime? _nextOccurrence({
    required int hour,
    required int minute,
    required Set<int> allowedDays,
    required int startHour,
    required int startMinute,
    required int endHour,
    required int endMinute,
  }) {
    final timeMinutes = hour * 60 + minute;
    final windowStart = startHour * 60 + startMinute;
    final windowEnd = endHour * 60 + endMinute;
    if (!_inWindow(timeMinutes, windowStart, windowEnd)) return null;
    final now = DateTime.now();
    for (var i = 0; i < 7; i++) {
      final candidate =
          DateTime(now.year, now.month, now.day + i, hour, minute);
      if (candidate.isBefore(now)) continue;
      // DateTime.weekday: Monday=1 … Sunday=7, matching notificationDays convention
      if (allowedDays.contains(candidate.weekday)) return candidate;
    }
    return null;
  }

  (String, String) _taskMessage(String title, NotificationTone tone) =>
      switch (tone) {
        NotificationTone.calm => ('Gentle reminder', 'Don\'t forget: $title'),
        NotificationTone.firm => ('Task due', '$title — complete it now'),
        _ => ('Task reminder', title),
      };

  (String, String) _routineMessage(String name, NotificationTone tone) =>
      switch (tone) {
        NotificationTone.calm =>
          ('Routine check-in', 'How about starting $name?'),
        NotificationTone.firm => ('Start now', '$name — begin now'),
        _ => ('Routine time', 'Time for $name'),
      };

  int _idFor(String id) => id.hashCode.abs() % 100000;
  int _routineIdFor(String id) => id.hashCode.abs() % 100000 + 100000;
  int _recoveryIdFor(String id) => id.hashCode.abs() % 100000 + 200000;
}
