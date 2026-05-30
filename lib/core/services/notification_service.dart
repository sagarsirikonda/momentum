import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/routine_model.dart';
import '../models/task_model.dart';
import '../models/user_settings_model.dart';

// ── Background notification action handler ────────────────────────────────────
// Must be top-level with this pragma so Flutter can call it from a background
// isolate when the app is killed.

@pragma('vm:entry-point')
Future<void> onNotificationAction(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();

  final payload = response.payload;
  if (payload == null) return;

  Map<String, dynamic> data;
  try {
    data = jsonDecode(payload) as Map<String, dynamic>;
  } catch (_) {
    return;
  }

  final taskId = data['taskId'] as String?;
  if (taskId == null) return;
  final title = data['title'] as String? ?? '';

  switch (response.actionId) {
    case 'done':
      await _bgMarkDone(taskId);
    case 'snooze':
      await _bgSnooze(taskId, title);
    case 'open':
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('pending_open_task', taskId);
  }
}

Future<void> _bgMarkDone(String taskId) async {
  // Open Hive only if not already open (app killed vs background)
  if (!Hive.isBoxOpen('tasks')) {
    await Hive.initFlutter();
    await Hive.openBox<String>('tasks');
  }
  final box = Hive.box<String>('tasks');
  final raw = box.get(taskId);
  if (raw != null) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    map['status'] = 'completed';
    map['completedAt'] = DateTime.now().toIso8601String();
    await box.put(taskId, jsonEncode(map));
  }
  // Cancel entire series
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@drawable/notification_icon'),
    ),
  );
  final base = taskId.hashCode.abs() % 100000;
  for (var i = 0; i < 4; i++) {
    await plugin.cancel(base + i);
  }
  await plugin.cancel(base + 50); // snooze slot
}

Future<void> _bgSnooze(String taskId, String title) async {
  tz_data.initializeTimeZones();
  final tzName = await FlutterTimezone.getLocalTimezone();
  tz.setLocalLocation(tz.getLocation(tzName));

  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@drawable/notification_icon'),
    ),
  );
  final ap = plugin.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  final canExact = await ap?.canScheduleExactNotifications() ?? true;
  final fireAt =
      tz.TZDateTime.now(tz.local).add(const Duration(minutes: 15));

  await plugin.zonedSchedule(
    taskId.hashCode.abs() % 100000 + 50,
    'Snoozed reminder',
    title.isNotEmpty ? title : 'Task reminder',
    fireAt,
    const NotificationDetails(
      android: AndroidNotificationDetails(
        'tasks_channel',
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
    payload: jsonEncode({'taskId': taskId, 'title': title}),
  );
}

// ── NotificationService ───────────────────────────────────────────────────────

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();

  static const _tasksChannelId = 'tasks_channel';
  static const _routinesChannelId = 'routines_channel_v2';
  static const _recoveryChannelId = 'recovery_channel';

  // Set by the app to handle "Open Task" taps when the app is in foreground.
  static void Function(String taskId)? onOpenTask;

  // ── Vibration patterns ────────────────────────────────────────────────────

  static final _mediumVibration = Int64List.fromList([0, 300, 150, 300]);
  static final _hardVibration =
      Int64List.fromList([0, 500, 150, 500, 150, 500]);

  // ── Notification actions (medium / hard only) ─────────────────────────────

  static const _taskActions = [
    AndroidNotificationAction(
      'done',
      'Done',
      showsUserInterface: false,
      cancelNotification: true,
    ),
    AndroidNotificationAction(
      'snooze',
      'Snooze 15m',
      showsUserInterface: false,
    ),
    AndroidNotificationAction(
      'open',
      'Open Task',
      showsUserInterface: true,
    ),
  ];

  // ── Init ──────────────────────────────────────────────────────────────────

  Future<void> init() async {
    tz_data.initializeTimeZones();
    final tzName = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(tzName));

    const android =
        AndroidInitializationSettings('@drawable/notification_icon');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: darwin),
      onDidReceiveNotificationResponse: _onForegroundAction,
      onDidReceiveBackgroundNotificationResponse: onNotificationAction,
    );

    final ap = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await ap?.createNotificationChannel(
      const AndroidNotificationChannel(
        _tasksChannelId,
        'Task Reminders',
        description: 'Reminders for scheduled tasks',
        importance: Importance.high,
      ),
    );
    await ap?.deleteNotificationChannel('routines_channel');
    await ap?.createNotificationChannel(
      const AndroidNotificationChannel(
        _routinesChannelId,
        'Routine Reminders',
        description: 'Reminders for routine time windows',
        importance: Importance.high,
      ),
    );
    await ap?.createNotificationChannel(
      const AndroidNotificationChannel(
        _recoveryChannelId,
        'Recovery Alerts',
        description: 'Alerts for tasks nearing their recovery deadline',
        importance: Importance.high,
      ),
    );
  }

  // ── Foreground action handler ─────────────────────────────────────────────

  void _onForegroundAction(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null) return;
    Map<String, dynamic> data;
    try {
      data = jsonDecode(payload) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    final taskId = data['taskId'] as String?;
    if (taskId == null) return;
    final title = data['title'] as String? ?? '';

    switch (response.actionId) {
      case 'done':
        _bgMarkDone(taskId);
      case 'snooze':
        _bgSnooze(taskId, title);
      case 'open':
        onOpenTask?.call(taskId);
    }
  }

  // ── Permissions ───────────────────────────────────────────────────────────

  Future<bool> requestPermission() async {
    final ap = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (ap != null) return await ap.requestNotificationsPermission() ?? false;
    final ip = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ip != null) {
      return await ip.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return false;
  }

  Future<bool> isPermissionGranted() async {
    final ap = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await ap?.areNotificationsEnabled() ?? true;
  }

  Future<void> openExactAlarmSettings() async {
    final ap = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await ap?.requestExactAlarmsPermission();
  }

  // ── On app open ───────────────────────────────────────────────────────────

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

  // ── Task reminders ────────────────────────────────────────────────────────

  /// Schedules 1, 3, or 4 notifications depending on task effort level.
  /// Returns null on success, empty string for expected no-ops, error string
  /// on failure.
  Future<String?> scheduleTaskReminder(
      TaskModel task, UserSettings settings) async {
    if (!settings.notificationsEnabled || !settings.taskReminders) return '';
    final reminderAt = task.reminderAt;
    if (reminderAt == null || reminderAt.isBefore(DateTime.now())) return '';

    // Respect active days preference
    if (!settings.notificationDays.contains(reminderAt.weekday)) return '';

    // Respect active hours window (supports cross-midnight ranges)
    final reminderMinutes = reminderAt.hour * 60 + reminderAt.minute;
    final windowStart = settings.notificationStartHour * 60 +
        settings.notificationStartMinute;
    final windowEnd =
        settings.notificationEndHour * 60 + settings.notificationEndMinute;
    if (!_inWindow(reminderMinutes, windowStart, windowEnd)) return '';

    final canExact = await _canExactAlarm();
    final payload =
        jsonEncode({'taskId': task.id, 'title': task.title});
    final offsets = _offsetsFor(task.effort);

    try {
      for (var i = 0; i < offsets.length; i++) {
        final fireAt = reminderAt.add(offsets[i]);
        if (fireAt.isBefore(DateTime.now())) continue;

        await _plugin.zonedSchedule(
          _idFor(task.id) + i,
          _seriesTitle(task.title, i, offsets.length, settings.notificationTone),
          _seriesBody(task.title, i, settings.notificationTone),
          tz.TZDateTime.from(fireAt, tz.local),
          NotificationDetails(
            android: AndroidNotificationDetails(
              _tasksChannelId,
              'Task Reminders',
              importance: Importance.high,
              priority: Priority.high,
              vibrationPattern: _vibrationFor(task.effort),
              actions: _taskActions,
            ),
          ),
          androidScheduleMode: canExact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: payload,
        );
      }
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  /// Cancels all notifications for a task — the full series (0–3) plus the
  /// snooze slot (50). Cancelling a non-existent ID is a no-op.
  Future<void> cancelTaskReminder(String taskId) async {
    final base = _idFor(taskId);
    for (var i = 0; i < 4; i++) {
      await _plugin.cancel(base + i);
    }
    await _plugin.cancel(base + 50); // snooze slot
  }

  Future<void> cancelRoutineReminder(String routineId) async {
    await _plugin.cancel(_routineIdFor(routineId));
  }

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  // ── Routine reminders ─────────────────────────────────────────────────────

  Future<void> scheduleRoutineReminder(
      RoutineModel routine, UserSettings settings) async {
    final plannedStart = routine.plannedStart;
    if (plannedStart == null) return;

    final allowedDays = routine.activeDays.intersection(settings.notificationDays);
    if (allowedDays.isEmpty) return;

    final next = _nextOccurrence(
      hour: plannedStart.hour,
      minute: plannedStart.minute,
      allowedDays: allowedDays,
      startHour: settings.notificationStartHour,
      startMinute: settings.notificationStartMinute,
      endHour: settings.notificationEndHour,
      endMinute: settings.notificationEndMinute,
    );
    if (next == null) return;

    final canExact = await _canExactAlarm();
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

  // ── Recovery alerts ───────────────────────────────────────────────────────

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

  // ── Helpers ───────────────────────────────────────────────────────────────

  // Reminder offsets per effort level.
  List<Duration> _offsetsFor(TaskEffort effort) => switch (effort) {
        TaskEffort.low => [Duration.zero],
        TaskEffort.medium => [
            Duration.zero,
            const Duration(minutes: 15),
            const Duration(minutes: 45),
          ],
        TaskEffort.high => [
            Duration.zero,
            const Duration(minutes: 10),
            const Duration(minutes: 30),
            const Duration(minutes: 60),
          ],
      };

  Int64List? _vibrationFor(TaskEffort effort) => switch (effort) {
        TaskEffort.low => null,
        TaskEffort.medium => _mediumVibration,
        TaskEffort.high => _hardVibration,
      };

  String _seriesTitle(
      String taskTitle, int index, int total, NotificationTone tone) {
    if (index == 0) return _taskMessage(taskTitle, tone).$1;
    if (index == total - 1) return 'Final reminder';
    return 'Follow-up reminder';
  }

  String _seriesBody(
      String taskTitle, int index, NotificationTone tone) {
    if (index == 0) return _taskMessage(taskTitle, tone).$2;
    return taskTitle;
  }

  Future<bool> _canExactAlarm() async {
    final ap = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await ap?.canScheduleExactNotifications() ?? true;
  }

  // Returns true if [minutes] falls within [windowStart, windowEnd).
  // Handles cross-midnight ranges (e.g. 06:30–00:30) where end < start.
  bool _inWindow(int minutes, int windowStart, int windowEnd) {
    if (windowEnd > windowStart) {
      return minutes >= windowStart && minutes < windowEnd;
    } else {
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
