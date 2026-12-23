import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import '../models/routine_model.dart';
import '../models/streak_model.dart';
import '../models/task_model.dart';
import '../models/user_settings_model.dart';
import '../theme/app_colors.dart';
import '../utils/momentum_day.dart';
import 'notification_service.dart';

/// What the home screen widgets show, as one JSON snapshot.
///
/// The widgets (Kotlin / Jetpack Glance, android/app/src/main/kotlin/.../widgets)
/// read this snapshot and work out the time-dependent parts themselves (which
/// task is "Next up", which times are missed), so they stay right between app
/// opens. `validUntil` is the next daily reset; after it the widgets ask the
/// user to open the app instead of showing yesterday.
class WidgetSnapshotInput {
  final bool signedIn;
  final List<TaskModel> todayTasks;
  final List<RoutineModel> todayRoutines;
  final List<RoutineModel> allRoutines;
  final int carriedCount;
  final UserSettings settings;
  final StreakData streak;
  final int routinesPoints;
  final int recoveryPoints;

  const WidgetSnapshotInput({
    required this.signedIn,
    required this.todayTasks,
    required this.todayRoutines,
    required this.allRoutines,
    required this.carriedCount,
    required this.settings,
    required this.streak,
    required this.routinesPoints,
    required this.recoveryPoints,
  });
}

class HomeWidgetService {
  HomeWidgetService._();
  static final HomeWidgetService instance = HomeWidgetService._();

  /// Key read by WidgetData.kt.
  static const dataKey = 'momentum_widget_data';

  static const _receivers = [
    'com.momentum.momentum.widgets.TodayWidgetReceiver',
    'com.momentum.momentum.widgets.NextUpWidgetReceiver',
    'com.momentum.momentum.widgets.ScoreWidgetReceiver',
    'com.momentum.momentum.widgets.QuickAddWidgetReceiver',
  ];

  WidgetSnapshotInput? _latest;
  String? _lastWritten;
  Timer? _debounce;
  AppLifecycleListener? _lifecycle;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Queue a refresh. Rapid changes (e.g. a reset touching many tasks) are
  /// coalesced into one write.
  void schedule(WidgetSnapshotInput input) {
    if (!_supported) return;
    _latest = input;
    // Re-write on every return to the app, so opening it always clears the
    // "A new day is ready" state and undoes any stale local tick.
    _lifecycle ??= AppLifecycleListener(onResume: () => _flush(force: true));
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _flush);
  }

  /// Writes a waiting change at once (a voice session is about to end and the
  /// process with it).
  Future<void> flushNow() async {
    // Provider changes reach [schedule] in a microtask; let them.
    await Future<void>.delayed(Duration.zero);
    _debounce?.cancel();
    await _flush();
  }

  Future<void> _flush({bool force = false}) async {
    final input = _latest;
    if (input == null) return;
    try {
      final json = jsonEncode(_build(input, DateTime.now()));
      if (!force && json == _lastWritten) return;
      await HomeWidget.saveWidgetData<String>(dataKey, json);
      for (final r in _receivers) {
        await HomeWidget.updateWidget(qualifiedAndroidName: r);
      }
      _lastWritten = json;
    } catch (e) {
      debugPrint('Home widget update failed: $e');
    }
  }

  Map<String, dynamic> _build(WidgetSnapshotInput i, DateTime now) {
    final s = i.settings;
    final day = momentumToday(now);
    final nextReset = DateTime(day.year, day.month, day.day + 1,
        s.dailyResetHour, s.dailyResetMinute);

    int weight(TaskEffort e) => switch (e) {
          TaskEffort.low => 1,
          TaskEffort.medium => 2,
          TaskEffort.high => 3,
        };
    String effortLabel(TaskEffort e) => switch (e) {
          TaskEffort.low => 'Light effort',
          TaskEffort.medium => 'Medium effort',
          TaskEffort.high => 'High effort',
        };

    // Pending first (timed ones in time order, then the rest), done last.
    final pending = i.todayTasks
        .where((t) => t.status != TaskStatus.completed)
        .toList()
      ..sort((a, b) {
        final ar = a.reminderAt, br = b.reminderAt;
        if (ar != null && br != null) return ar.compareTo(br);
        if (ar != null) return -1;
        if (br != null) return 1;
        return a.createdAt.compareTo(b.createdAt);
      });
    final done =
        i.todayTasks.where((t) => t.status == TaskStatus.completed).toList();

    Map<String, dynamic> task(TaskModel t, bool isDone) {
      final at = t.reminderAt;
      final minute =
          at == null ? null : DateTime(at.year, at.month, at.day, at.hour, at.minute);
      return {
        'id': t.id,
        'title': t.title,
        'done': isDone,
        'at': minute?.millisecondsSinceEpoch,
        'time': at == null ? null : DateFormat('h:mm a').format(at).toLowerCase(),
        'effort': effortLabel(t.effort),
        'w': weight(t.effort),
      };
    }

    // Routine colours follow creation order, as on the Routines screen.
    final byCreated = [...i.allRoutines]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final colorOf = {
      for (var n = 0; n < byCreated.length; n++)
        byCreated[n].id: AppColors.routineColor(n).toARGB32(),
    };
    final routines = [...i.todayRoutines]..sort((a, b) {
        final at = a.plannedStart, bt = b.plannedStart;
        if (at == null && bt == null) return a.name.compareTo(b.name);
        if (at == null) return 1;
        if (bt == null) return -1;
        return (at.hour * 60 + at.minute).compareTo(bt.hour * 60 + bt.minute);
      });

    // Streak if today counts (70% of today's tasks done), for the score.
    final st = i.streak;
    final todayKey = momentumTodayKey(now);
    final yesterdayKey = DateFormat('yyyy-MM-dd')
        .format(DateTime(day.year, day.month, day.day - 1));
    final activeToday = st.lastActiveDate == todayKey;
    final streakIfActive = activeToday
        ? st.current
        : (st.lastActiveDate == yesterdayKey ? st.current + 1 : 1);
    final streakIfNot = activeToday ? st.current - 1 : st.current;

    return {
      'v': 2,
      'signedIn': i.signedIn,
      'validUntil': nextReset.millisecondsSinceEpoch,
      'tasks': [
        for (final t in pending) task(t, false),
        for (final t in done) task(t, true),
      ],
      'carried': i.carriedCount,
      'routines': [
        for (final r in routines) _routine(r, colorOf[r.id]),
      ],
      'score': {
        'routines': i.routinesPoints,
        'recovery': i.recoveryPoints,
        'streakIfActive': streakIfActive,
        'streakIfNot': streakIfNot < 0 ? 0 : streakIfNot,
        'paused': st.isPaused,
      },
    };
  }

  Map<String, dynamic> _routine(RoutineModel r, int? color) {
    final mins = r.recentLogs
        .where((l) => happenedMomentumToday(l.date))
        .fold(0, (sum, l) => sum + l.minutesLogged);
    final logged = mins > 0;
    final h = mins ~/ 60, m = mins % 60;
    final dur = h > 0 ? (m > 0 ? '${h}h ${m}m' : '${h}h') : '${m}m';
    return {
      'id': r.id,
      'name': r.name,
      'color': color ?? AppColors.routineColor(0).toARGB32(),
      'logged': logged,
      'label': logged ? dur : (r.plannedStart?.format() ?? ''),
    };
  }
}

/// Runs in a background isolate when a task is ticked (or un-ticked) on a
/// widget. The widget has already shown the change; this queues it for the
/// app. Done also clears the task's reminders, exactly like Done on a reminder.
@pragma('vm:entry-point')
Future<void> homeWidgetBackgroundCallback(Uri? uri) async {
  if (uri == null || uri.pathSegments.isEmpty) return;
  if (uri.host != 'done' && uri.host != 'undo') return;
  WidgetsFlutterBinding.ensureInitialized();
  await queueTaskAction(uri.pathSegments.first, '', uri.host);
}

/// Routes taps on the home screen widgets (momentum://… links) into the app.
///
/// A tap can arrive before the app is ready (cold start, splash, sign-in), so
/// it's held until the Today screen attaches a handler after its startup work.
class HomeWidgetLinks {
  HomeWidgetLinks._();

  static Uri? _pending;
  static void Function(Uri uri)? _handler;
  static StreamSubscription<Uri?>? _sub;

  /// One tap can be reported twice: as a click and as the launch intent.
  static (String, DateTime)? _last;

  /// Call once in main(), before runApp.
  static Future<void> init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await HomeWidget.registerInteractivityCallback(
          homeWidgetBackgroundCallback);
      _sub ??= HomeWidget.widgetClicked.listen(_accept);
      _accept(await HomeWidget.initiallyLaunchedFromHomeWidget());
    } catch (e) {
      debugPrint('Home widget link init failed: $e');
    }
  }

  static void _accept(Uri? uri) {
    if (uri == null || uri.scheme != 'momentum') return;
    final now = DateTime.now();
    if (_last case (final last, final at)
        when last == '$uri' && now.difference(at) < const Duration(seconds: 1)) {
      return;
    }
    _last = ('$uri', now);
    final h = _handler;
    if (h != null) {
      h(uri);
    } else {
      _pending = uri;
    }
  }

  /// The app opened on an engine a voice session had already started, so the
  /// tap that opened it hasn't been seen by [init].
  static Future<void> recheck() async {
    try {
      _accept(await HomeWidget.initiallyLaunchedFromHomeWidget());
    } catch (_) {}
  }

  static void attach(void Function(Uri uri) handler) {
    _handler = handler;
    final p = _pending;
    _pending = null;
    if (p != null) handler(p);
  }

  static void detach(void Function(Uri uri) handler) {
    if (identical(_handler, handler)) _handler = null;
  }
}
