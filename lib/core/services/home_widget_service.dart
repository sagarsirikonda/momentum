import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import '../models/routine_model.dart';
import '../models/task_model.dart';
import '../models/user_settings_model.dart';

/// Everything the Android home screen widgets show, as one JSON snapshot.
///
/// The widgets (Kotlin / Jetpack Glance, android/app/src/main/kotlin/.../widgets)
/// only read this snapshot — the app does all the logic. The snapshot carries
/// `validUntil` (the next daily reset); after that the widgets show
/// "Open Momentum to start your day" instead of yesterday's list.
class WidgetSnapshotInput {
  final bool signedIn;
  final List<TaskModel> todayTasks;
  final List<RoutineModel> todayRoutines;
  final List<TaskModel> upcomingTasks;
  final List<TaskModel> carriedTasks;
  final UserSettings settings;

  const WidgetSnapshotInput({
    required this.signedIn,
    required this.todayTasks,
    required this.todayRoutines,
    required this.upcomingTasks,
    required this.carriedTasks,
    required this.settings,
  });
}

class HomeWidgetService {
  HomeWidgetService._();
  static final HomeWidgetService instance = HomeWidgetService._();

  /// SharedPreferences key read by WidgetData.kt.
  static const dataKey = 'momentum_widget_data';

  static const _receivers = [
    'com.momentum.momentum.widgets.TodayWidgetReceiver',
    'com.momentum.momentum.widgets.QuickAddWidgetReceiver',
    'com.momentum.momentum.widgets.NextUpWidgetReceiver',
    'com.momentum.momentum.widgets.UpcomingWidgetReceiver',
    'com.momentum.momentum.widgets.CarriedWidgetReceiver',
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
    // Re-stamp validUntil whenever the app comes back to the foreground, so
    // opening the app always clears the "Open Momentum" state.
    _lifecycle ??= AppLifecycleListener(onResume: () => _flush(force: true));
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _flush);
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

  // ── Snapshot ──────────────────────────────────────────────────────────────

  Map<String, dynamic> _build(WidgetSnapshotInput i, DateTime now) {
    final s = i.settings;
    final todayReset = DateTime(
        now.year, now.month, now.day, s.dailyResetHour, s.dailyResetMinute);
    // The app's "day" starts at the reset time, not at midnight.
    final lastReset = now.isBefore(todayReset)
        ? todayReset.subtract(const Duration(days: 1))
        : todayReset;
    final nextReset = lastReset.add(const Duration(days: 1));
    final appDay = DateTime(lastReset.year, lastReset.month, lastReset.day);

    final timeFmt = DateFormat('h:mm a');
    String? timeOf(DateTime? d) =>
        d == null ? null : timeFmt.format(d).toLowerCase();

    // Pending first (reminders in time order, then the rest), done last.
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
    final done = i.todayTasks
        .where((t) => t.status == TaskStatus.completed)
        .toList();

    final routines = [...i.todayRoutines]..sort((a, b) {
        final at = a.plannedStart, bt = b.plannedStart;
        if (at == null && bt == null) return a.name.compareTo(b.name);
        if (at == null) return 1;
        if (bt == null) return -1;
        return (at.hour * 60 + at.minute).compareTo(bt.hour * 60 + bt.minute);
      });

    // Upcoming: "Today" (pending count) + one row per future date.
    final upcoming = <Map<String, dynamic>>[];
    if (pending.isNotEmpty) {
      upcoming.add({
        'day': 'Today',
        'title': pending.first.title,
        'id': pending.first.id,
        'more': pending.length - 1,
      });
    }
    final byDate = <DateTime, List<TaskModel>>{};
    for (final t in i.upcomingTasks) {
      final d = t.scheduledDate!;
      byDate.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(t);
    }
    final tomorrow = appDay.add(const Duration(days: 1));
    for (final e in byDate.entries) {
      if (upcoming.length >= 8) break;
      final label = _sameDay(e.key, tomorrow)
          ? 'Tomorrow'
          : DateFormat('EEE d').format(e.key);
      upcoming.add({
        'day': label,
        'title': e.value.first.title,
        'id': e.value.first.id,
        'more': e.value.length - 1,
      });
    }

    final carried = [...i.carriedTasks]
      ..sort((a, b) => (b.carriedDays ?? 1).compareTo(a.carriedDays ?? 1));

    return {
      'v': 1,
      'signedIn': i.signedIn,
      'validUntil': nextReset.millisecondsSinceEpoch,
      'dayLabel': DateFormat('EEE, d MMM').format(appDay),
      'today': [
        for (final t in pending)
          {'id': t.id, 'title': t.title, 'done': false, 'time': timeOf(t.reminderAt)},
        for (final t in done)
          {'id': t.id, 'title': t.title, 'done': true, 'time': null},
      ],
      'routines': [
        for (final r in routines)
          {
            'id': r.id,
            'name': r.name,
            'time': r.plannedTimeLabel,
            'logged': r.recentLogs.any((l) => _sameDay(l.date, now)),
          },
      ],
      'upcoming': upcoming,
      'carried': [
        for (final t in carried)
          {'id': t.id, 'title': t.title, 'days': t.carriedDays ?? 1},
      ],
    };
  }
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

  /// Call once in main(), before runApp.
  static Future<void> init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      _accept(await HomeWidget.initiallyLaunchedFromHomeWidget());
      _sub ??= HomeWidget.widgetClicked.listen(_accept);
    } catch (e) {
      debugPrint('Home widget link init failed: $e');
    }
  }

  static void _accept(Uri? uri) {
    if (uri == null || uri.scheme != 'momentum') return;
    final h = _handler;
    if (h != null) {
      h(uri);
    } else {
      _pending = uri;
    }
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

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
