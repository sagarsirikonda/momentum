import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/routine_model.dart';
import '../models/task_model.dart';
import '../models/user_settings_model.dart';

// ── Task reminder actions (Done / Snooze 15m) ─────────────────────────────────
// Android runs these buttons in a separate background isolate, even while the
// app is open. That isolate must not write app data itself (the app keeps its
// own copy in memory and would overwrite it), so it only:
//   1. clears / re-schedules the notification, and
//   2. queues the action in SharedPreferences and pings the app if it's alive.
// The app applies queued actions through its normal task logic (score, streak,
// sync) right away when running, otherwise on its next start.

const _pendingActionsKey = 'pending_task_actions';
const _actionPortName = 'momentum_task_actions';

/// A Done / Snooze tapped on a reminder, waiting for the app to apply it.
class PendingTaskAction {
  final String taskId;
  final String action; // 'done' | 'snooze' | 'undo' (un-ticked on a widget)
  /// Done / undo: when it was tapped. Snooze: the new reminder time.
  final DateTime at;

  const PendingTaskAction(this.taskId, this.action, this.at);

  Map<String, dynamic> toJson() =>
      {'taskId': taskId, 'action': action, 'at': at.toIso8601String()};

  static PendingTaskAction? fromJson(String raw) {
    try {
      final d = jsonDecode(raw) as Map<String, dynamic>;
      return PendingTaskAction(d['taskId'] as String, d['action'] as String,
          DateTime.parse(d['at'] as String));
    } catch (_) {
      return null;
    }
  }
}

@pragma('vm:entry-point')
Future<void> onNotificationAction(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  await _handleTaskAction(response);
}

Future<void> _handleTaskAction(NotificationResponse response) async {
  final action = response.actionId;
  if (action != 'done' && action != 'snooze') return;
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
  await queueTaskAction(taskId, title, action!);
}

/// Done / Snooze from outside the app (a reminder button or a home screen
/// widget): clears the task's reminders and queues the action for the app.
/// Safe to call from a background isolate.
Future<void> queueTaskAction(String taskId, String title, String action) async {
  if (action == 'undo') {
    // Un-ticked on a widget: nothing to cancel, just tell the app.
    await _enqueue(PendingTaskAction(taskId, action, DateTime.now()));
    return;
  }
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@drawable/notification_icon'),
    ),
  );
  // Either way, the rest of this reminder's series is no longer wanted.
  final base = taskId.hashCode.abs() % 100000;
  for (var i = 0; i < 4; i++) {
    await plugin.cancel(base + i);
  }
  await plugin.cancel(base + 50); // snooze slot

  var at = DateTime.now();
  if (action == 'snooze') {
    at = DateTime(at.year, at.month, at.day, at.hour, at.minute)
        .add(const Duration(minutes: 15));
    // Fire the snoozed reminder even if the app isn't opened before then.
    await _scheduleSnoozed(plugin, taskId, title, at);
  }

  await _enqueue(PendingTaskAction(taskId, action, at));
}

Future<void> _enqueue(PendingTaskAction a) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final queue = prefs.getStringList(_pendingActionsKey) ?? <String>[];
  queue.add(jsonEncode(a.toJson()));
  await prefs.setStringList(_pendingActionsKey, queue);

  // App running? Tell it to apply the action now.
  IsolateNameServer.lookupPortByName(_actionPortName)?.send(null);
}

Future<void> _scheduleSnoozed(FlutterLocalNotificationsPlugin plugin,
    String taskId, String title, DateTime at) async {
  tz_data.initializeTimeZones();
  final tzName = await FlutterTimezone.getLocalTimezone();
  tz.setLocalLocation(tz.getLocation(tzName));

  final ap = plugin.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  final canExact = await ap?.canScheduleExactNotifications() ?? true;

  await plugin.zonedSchedule(
    taskId.hashCode.abs() % 100000 + 50,
    title.isNotEmpty ? title : 'Task reminder',
    'Snoozed for 15 minutes',
    tz.TZDateTime.from(at, tz.local),
    const NotificationDetails(
      android: AndroidNotificationDetails(
        'tasks_channel',
        'Task Reminders',
        importance: Importance.high,
        priority: Priority.high,
        actions: NotificationService._taskActions,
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

  /// Set by the app: "Open app" (or a tap on the notification) while running.
  static void Function()? onOpenApp;

  /// Set by the app: Done / Snooze were queued, apply them now.
  static void Function()? onPendingActions;

  ReceivePort? _actionPort;

  /// Takes (and clears) the Done / Snooze actions waiting to be applied.
  static Future<List<PendingTaskAction>> takePendingActions(
      SharedPreferences prefs) async {
    await prefs.reload();
    final raw = prefs.getStringList(_pendingActionsKey);
    if (raw == null || raw.isEmpty) return const [];
    await prefs.remove(_pendingActionsKey);
    return raw
        .map(PendingTaskAction.fromJson)
        .whereType<PendingTaskAction>()
        .toList();
  }

  // ── Vibration patterns ────────────────────────────────────────────────────

  static final _mediumVibration = Int64List.fromList([0, 300, 150, 300]);
  static final _hardVibration =
      Int64List.fromList([0, 500, 150, 500, 150, 500]);

  // ── Notification actions ──────────────────────────────────────────────────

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
      cancelNotification: true,
    ),
    AndroidNotificationAction(
      'open',
      'Open app',
      showsUserInterface: true,
      cancelNotification: true,
    ),
  ];

  // ── Init ──────────────────────────────────────────────────────────────────

  Future<void> init() async {
    tz_data.initializeTimeZones();
    final tzName = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(tzName));

    // Lets the background action isolate wake this (running) app.
    if (_actionPort == null) {
      final port = ReceivePort();
      IsolateNameServer.removePortNameMapping(_actionPortName);
      IsolateNameServer.registerPortWithName(port.sendPort, _actionPortName);
      port.listen((_) => onPendingActions?.call());
      _actionPort = port;
    }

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

  // ── Foreground handler ────────────────────────────────────────────────────
  // Taps on the notification itself and "Open app" arrive here (the app is
  // opened for them). Done / Snooze normally go to the background handler.

  void _onForegroundAction(NotificationResponse response) {
    switch (response.actionId) {
      case 'done':
      case 'snooze':
        _handleTaskAction(response);
      default:
        onOpenApp?.call();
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
    final windowStart =
        settings.notificationStartHour * 60 + settings.notificationStartMinute;
    final windowEnd =
        settings.notificationEndHour * 60 + settings.notificationEndMinute;
    if (!_inWindow(reminderMinutes, windowStart, windowEnd)) return '';

    final canExact = await _canExactAlarm();
    final payload = jsonEncode({'taskId': task.id, 'title': task.title});
    final offsets = _offsetsFor(task.effort);

    try {
      for (var i = 0; i < offsets.length; i++) {
        final fireAt = reminderAt.add(offsets[i]);
        if (fireAt.isBefore(DateTime.now())) continue;

        await _plugin.zonedSchedule(
          _idFor(task.id) + i,
          _seriesTitle(
              task.title, i, offsets.length, settings.notificationTone),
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

    final allowedDays =
        routine.activeDays.intersection(settings.notificationDays);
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

  String _seriesBody(String taskTitle, int index, NotificationTone tone) {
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
        NotificationTone.calm => (
            'Routine check-in',
            'How about starting $name?'
          ),
        NotificationTone.firm => ('Start now', '$name — begin now'),
        _ => ('Routine time', 'Time for $name'),
      };

  int _idFor(String id) => id.hashCode.abs() % 100000;
  int _routineIdFor(String id) => id.hashCode.abs() % 100000 + 100000;
  int _recoveryIdFor(String id) => id.hashCode.abs() % 100000 + 200000;
}
