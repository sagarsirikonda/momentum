import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../core/models/daily_log_model.dart';
import '../../core/models/recovery_task_model.dart';
import '../../core/models/repeat_template_model.dart';
import '../../core/models/routine_model.dart';
import '../../core/models/task_model.dart';

/// Everything the Insights screen shows, worked out from data the app already
/// records. Pure calculations (no Flutter widgets), so it's easy to test.
///
/// A period is the [days] days ending *yesterday*: a day's log is only written
/// at the daily reset, so today would always look empty.
@immutable
class InsightsData {
  final int days;
  final DateTime start;
  final DateTime end;

  // Review
  final int activeDays;
  final int? avgScore;
  final int? prevAvgScore;
  final int longestRun;
  final String reviewSentence;

  // Trend: 7-day rolling average per day (inactive days count as 0)
  final List<double> trend;
  final List<double> prevTrend;

  // Rhythm
  final List<double?> weekdayAvg; // Mon..Sun, null = no data
  final List<int> completionBuckets; // see [completionBucketLabels]
  final String? rhythmSentence;

  // Effort: tasks planned in the period whose effort is still known
  final Map<TaskEffort, ({int total, int done})> effort;

  // Follow-through
  final int plannedTasks;
  final int doneOnDay;
  final int recoveryAssigned;
  final int recoveryDone;
  final Map<int, int> recoveryByLevel; // 1, 2, 3 (3 = 3 and above)
  final String? slippingTitle;
  final int slippingCount;

  // Routines, streaks, repeat habits, bests
  final List<RoutineInsight> routines;
  final List<bool> streakDays; // one per day of the period
  final List<int> recentRuns; // most recent run lengths, oldest first
  final List<HabitInsight> habits;
  final PersonalBests bests;

  const InsightsData({
    required this.days,
    required this.start,
    required this.end,
    required this.activeDays,
    required this.avgScore,
    required this.prevAvgScore,
    required this.longestRun,
    required this.reviewSentence,
    required this.trend,
    required this.prevTrend,
    required this.weekdayAvg,
    required this.completionBuckets,
    required this.rhythmSentence,
    required this.effort,
    required this.plannedTasks,
    required this.doneOnDay,
    required this.recoveryAssigned,
    required this.recoveryDone,
    required this.recoveryByLevel,
    required this.slippingTitle,
    required this.slippingCount,
    required this.routines,
    required this.streakDays,
    required this.recentRuns,
    required this.habits,
    required this.bests,
  });

  bool get isEmpty => activeDays == 0;

  static const completionBucketLabels = [
    'Before 9 AM',
    '9 AM – 12',
    '12 – 4 PM',
    '4 – 8 PM',
    'After 8 PM',
  ];

  static const _bucketPhrases = [
    'before 9 in the morning',
    'between 9 AM and noon',
    'between noon and 4 PM',
    'between 4 and 8 PM',
    'after 8 in the evening',
  ];

  static int _bucketFor(int hour) {
    if (hour >= 5 && hour < 9) return 0;
    if (hour >= 9 && hour < 12) return 1;
    if (hour >= 12 && hour < 16) return 2;
    if (hour >= 16 && hour < 20) return 3;
    return 4;
  }

  static final _key = DateFormat('yyyy-MM-dd');

  static DateTime _d(DateTime t) => DateTime(t.year, t.month, t.day);
  static DateTime _add(DateTime t, int days) =>
      DateTime(t.year, t.month, t.day + days);

  static InsightsData compute({
    required int days,
    required Map<String, DailyLog> logs,
    required List<TaskModel> tasks,
    required List<RecoveryTask> recovery,
    required List<RoutineModel> routines,
    required List<RepeatTemplate> templates,
    required Map<String, String> Function(String date) suggestionState,
    required int longestStreakEver,
    DateTime? now,
  }) {
    final today = _d(now ?? DateTime.now());
    final end = _add(today, -1);
    final start = _add(end, -(days - 1));
    final dates = [for (var i = 0; i < days; i++) _add(start, i)];
    final keys = dates.map(_key.format).toList();
    DailyLog? logOn(DateTime d) => logs[_key.format(d)];

    // ── Review ──────────────────────────────────────────────────────────────
    final periodLogs = [
      for (final k in keys)
        if (logs[k] != null) logs[k]!
    ];
    final activeDays = periodLogs.length;
    int? avgOf(Iterable<DailyLog> l) => l.isEmpty
        ? null
        : (l.fold(0, (s, x) => s + x.score) / l.length).round();
    final avg = avgOf(periodLogs);
    final prevLogs = [
      for (var i = 1; i <= days; i++)
        if (logOn(_add(start, -i)) != null) logOn(_add(start, -i))!,
    ];
    final prevAvg = avgOf(prevLogs);

    var longestRun = 0, run = 0;
    for (final k in keys) {
      run = logs.containsKey(k) ? run + 1 : 0;
      if (run > longestRun) longestRun = run;
    }

    final change = (avg != null && prevAvg != null) ? avg - prevAvg : null;
    final lead = change == null
        ? 'Here is how the last $days days went.'
        : change >= 5
            ? 'A stronger stretch than the one before.'
            : change <= -5
                ? 'A quieter stretch than the one before.'
                : 'A steady stretch.';
    final review = activeDays == 0
        ? 'No active days in this period yet.'
        : '$lead You showed up $activeDays of $days days'
            '${avg != null ? ' and averaged $avg' : ''}.';

    // ── Trend (7-day rolling, inactive = 0) ─────────────────────────────────
    List<double> rolling(DateTime from) => [
          for (var i = 0; i < days; i++)
            () {
              var sum = 0;
              for (var j = 0; j < 7; j++) {
                sum += logOn(_add(from, i - j))?.score ?? 0;
              }
              return sum / 7;
            }(),
        ];
    final trend = rolling(start);
    final prevTrend = rolling(_add(start, -days));

    // ── Rhythm ──────────────────────────────────────────────────────────────
    final wdSum = List<int>.filled(7, 0), wdCount = List<int>.filled(7, 0);
    for (final d in dates) {
      final l = logOn(d);
      if (l == null) continue;
      wdSum[d.weekday - 1] += l.score;
      wdCount[d.weekday - 1]++;
    }
    final weekdayAvg = [
      for (var i = 0; i < 7; i++)
        wdCount[i] == 0 ? null : wdSum[i] / wdCount[i],
    ];

    final buckets = List<int>.filled(5, 0);
    for (final t in tasks) {
      final c = t.completedAt;
      if (c == null || t.status != TaskStatus.completed) continue;
      final day = _d(c);
      if (day.isBefore(start) || day.isAfter(end)) continue;
      buckets[_bucketFor(c.hour)]++;
    }
    final totalDone = buckets.fold(0, (a, b) => a + b);
    String? rhythm;
    if (totalDone >= 5) {
      var top = 0;
      for (var i = 1; i < 5; i++) {
        if (buckets[i] > buckets[top]) top = i;
      }
      rhythm = 'You get the most done ${_bucketPhrases[top]}. '
          'Set reminders for harder tasks in that window.';
    }

    // ── Effort & follow-through (from the planned tasks in each day's log) ──
    final effortOf = {for (final t in tasks) t.id: t.effort};
    final effortTotals = {
      for (final e in TaskEffort.values) e: (total: 0, done: 0),
    };
    var planned = 0, doneOnDay = 0;
    final missed = <String, int>{};
    for (final l in periodLogs) {
      for (final t in l.tasks) {
        planned++;
        if (t.completed) {
          doneOnDay++;
        } else {
          missed[t.title] = (missed[t.title] ?? 0) + 1;
        }
        final e = effortOf[t.id];
        if (e == null) continue;
        final cur = effortTotals[e]!;
        effortTotals[e] =
            (total: cur.total + 1, done: cur.done + (t.completed ? 1 : 0));
      }
    }
    String? slipping;
    var slippingCount = 0;
    missed.forEach((title, n) {
      if (n >= 2 && n > slippingCount) {
        slipping = title;
        slippingCount = n;
      }
    });

    // ── Recovery ────────────────────────────────────────────────────────────
    final startKey = keys.first, endKey = keys.last;
    final inPeriod = recovery.where((r) =>
        r.assignedDate.compareTo(startKey) >= 0 &&
        r.assignedDate.compareTo(endKey) <= 0);
    final byLevel = {1: 0, 2: 0, 3: 0};
    var recDone = 0, recTotal = 0;
    for (final r in inPeriod) {
      recTotal++;
      if (r.status == RecoveryStatus.completed) recDone++;
      final lvl = r.level >= 3 ? 3 : r.level;
      byLevel[lvl] = (byLevel[lvl] ?? 0) + 1;
    }

    // ── Routines ────────────────────────────────────────────────────────────
    final routineInsights = <RoutineInsight>[];
    for (final r in routines) {
      final created = _d(r.createdAt);
      final scheduled = dates
          .where(
              (d) => !d.isBefore(created) && r.activeDays.contains(d.weekday))
          .length;
      if (scheduled == 0) continue;
      final sessions = r.recentLogs.where((s) {
        final d = _d(s.date);
        return !d.isBefore(start) && !d.isAfter(end);
      }).toList();
      final loggedDays = sessions.map((s) => _key.format(s.date)).toSet();
      final mins = sessions.fold(0, (a, s) => a + s.minutesLogged);
      final drifts = <int>[];
      final plannedStart = r.plannedStart;
      if (plannedStart != null) {
        for (final s in sessions) {
          final a = s.actualStart;
          if (a == null) continue;
          var diff = (a.hour * 60 + a.minute) -
              (plannedStart.hour * 60 + plannedStart.minute);
          if (diff > 720) diff -= 1440;
          if (diff < -720) diff += 1440;
          drifts.add(diff);
        }
      }
      routineInsights.add(RoutineInsight(
        name: r.name,
        scheduledDays: scheduled,
        loggedDays: loggedDays.length.clamp(0, scheduled),
        avgMinutes:
            loggedDays.isEmpty ? null : (mins / loggedDays.length).round(),
        goalMinutes: r.totalMinutes,
        avgStartDrift: drifts.isEmpty
            ? null
            : (drifts.fold(0, (a, b) => a + b) / drifts.length).round(),
      ));
    }

    // ── Streaks (days that counted toward the streak) ───────────────────────
    final streakDays = [for (final k in keys) logs[k]?.streakDay ?? false];
    final runs = <int>[];
    run = 0;
    for (final s in streakDays) {
      if (s) {
        run++;
      } else if (run > 0) {
        runs.add(run);
        run = 0;
      }
    }
    if (run > 0) runs.add(run);
    final recentRuns = runs.length > 3 ? runs.sublist(runs.length - 3) : runs;

    // ── Repeat habits ───────────────────────────────────────────────────────
    final habits = <HabitInsight>[];
    for (final t in templates) {
      var added = 0, offered = 0;
      for (final k in keys) {
        final decision = suggestionState(k)[t.id];
        if (decision == null) continue;
        offered++;
        if (decision == 'accepted') added++;
      }
      habits.add(HabitInsight(
        title: t.title,
        added: added,
        offered: offered,
        skippedInARow: t.consecutiveSkips,
      ));
    }

    // ── Personal bests (all time) ───────────────────────────────────────────
    DailyLog? bestDay, mostTasks;
    for (final l in logs.values) {
      if (bestDay == null || l.score > bestDay.score) bestDay = l;
      if (mostTasks == null || l.tasksCompleted > mostTasks.tasksCompleted) {
        mostTasks = l;
      }
    }
    // Best calendar week (Mon–Sun), inactive days counting as 0.
    final weekStarts = <DateTime>{
      for (final l in logs.values)
        () {
          final d = DateTime.parse(l.date);
          return _add(d, -(d.weekday - 1));
        }(),
    };
    DateTime? bestWeek;
    var bestWeekAvg = -1;
    for (final w in weekStarts) {
      var sum = 0;
      for (var i = 0; i < 7; i++) {
        sum += logOn(_add(w, i))?.score ?? 0;
      }
      final a = (sum / 7).round();
      if (a > bestWeekAvg) {
        bestWeekAvg = a;
        bestWeek = w;
      }
    }

    return InsightsData(
      days: days,
      start: start,
      end: end,
      activeDays: activeDays,
      avgScore: avg,
      prevAvgScore: prevAvg,
      longestRun: longestRun,
      reviewSentence: review,
      trend: trend,
      prevTrend: prevTrend,
      weekdayAvg: weekdayAvg,
      completionBuckets: buckets,
      rhythmSentence: rhythm,
      effort: effortTotals,
      plannedTasks: planned,
      doneOnDay: doneOnDay,
      recoveryAssigned: recTotal,
      recoveryDone: recDone,
      recoveryByLevel: byLevel,
      slippingTitle: slipping,
      slippingCount: slippingCount,
      routines: routineInsights,
      streakDays: streakDays,
      recentRuns: recentRuns,
      habits: habits,
      bests: PersonalBests(
        bestDayScore: bestDay?.score,
        bestDayDate: bestDay == null ? null : DateTime.parse(bestDay.date),
        bestWeekAvg: bestWeek == null ? null : bestWeekAvg,
        bestWeekStart: bestWeek,
        longestStreak: longestStreakEver,
        mostTasks: mostTasks?.tasksCompleted,
        mostTasksDate:
            mostTasks == null ? null : DateTime.parse(mostTasks.date),
      ),
    );
  }
}

@immutable
class RoutineInsight {
  final String name;
  final int scheduledDays;
  final int loggedDays;
  final int? avgMinutes;
  final int goalMinutes;
  final int? avgStartDrift; // minutes; + late, − early

  const RoutineInsight({
    required this.name,
    required this.scheduledDays,
    required this.loggedDays,
    required this.avgMinutes,
    required this.goalMinutes,
    required this.avgStartDrift,
  });
}

@immutable
class HabitInsight {
  final String title;
  final int added;
  final int offered;
  final int skippedInARow;

  const HabitInsight({
    required this.title,
    required this.added,
    required this.offered,
    required this.skippedInARow,
  });
}

@immutable
class PersonalBests {
  final int? bestDayScore;
  final DateTime? bestDayDate;
  final int? bestWeekAvg;
  final DateTime? bestWeekStart;
  final int longestStreak;
  final int? mostTasks;
  final DateTime? mostTasksDate;

  const PersonalBests({
    required this.bestDayScore,
    required this.bestDayDate,
    required this.bestWeekAvg,
    required this.bestWeekStart,
    required this.longestStreak,
    required this.mostTasks,
    required this.mostTasksDate,
  });
}
