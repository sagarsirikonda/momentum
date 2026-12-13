import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../core/models/daily_log_model.dart';
import '../../core/models/recovery_task_model.dart';
import '../../core/models/repeat_template_model.dart';
import '../../core/models/routine_model.dart';
import '../../core/utils/momentum_day.dart';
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

  // Trend: one point per day, averaged over [trendWindow] days
  // (1 = daily score). Inactive days count as 0.
  final List<double> trend;
  final List<double> prevTrend;
  final int trendWindow;

  // Rhythm
  final List<double?> weekdayAvg; // Mon..Sun, null = no data
  final List<SweetSpotBucket> sweetSpot; // 1–2, 3, 4, 5+ tasks planned
  final String? sweetSpotSentence;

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
    required this.trendWindow,
    required this.weekdayAvg,
    required this.sweetSpot,
    required this.sweetSpotSentence,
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

  static const sweetSpotLabels = [
    '1–2 tasks',
    '3 tasks',
    '4 tasks',
    '5+ tasks'
  ];
  static const _sweetSpotPhrases = [
    '1–2 tasks',
    '3 tasks',
    '4 tasks',
    '5 or more'
  ];

  static int _sweetBucketFor(int planned) =>
      planned <= 2 ? 0 : (planned >= 5 ? 3 : planned - 2);

  /// Days averaged per trend point: daily for a week, a 30-day average for
  /// a year, a 7-day average otherwise.
  static int trendWindowFor(int days) => days <= 7 ? 1 : (days >= 365 ? 30 : 7);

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
    final today = _d(now ?? momentumToday());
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

    final review = activeDays == 0
        ? 'No active days in this period yet.'
        : 'You showed up $activeDays of $days days'
            '${avg != null ? ' and averaged $avg ${avg == 1 ? 'point' : 'points'}' : ''}.';

    // ── Trend (rolling average, inactive = 0) ───────────────────────────────
    final window = trendWindowFor(days);
    List<double> rolling(DateTime from) => [
          for (var i = 0; i < days; i++)
            () {
              var sum = 0;
              for (var j = 0; j < window; j++) {
                sum += logOn(_add(from, i - j))?.score ?? 0;
              }
              return sum / window;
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

    // Sweet spot: finish rate by how many tasks were planned that day.
    final sDays = List<int>.filled(4, 0),
        sPlanned = List<int>.filled(4, 0),
        sDone = List<int>.filled(4, 0);
    for (final l in periodLogs) {
      final n = l.tasks.length;
      if (n == 0) continue;
      final b = _sweetBucketFor(n);
      sDays[b]++;
      sPlanned[b] += n;
      sDone[b] += l.tasks.where((t) => t.completed).length;
    }
    final sweetSpot = [
      for (var i = 0; i < 4; i++)
        SweetSpotBucket(days: sDays[i], planned: sPlanned[i], done: sDone[i]),
    ];
    String? sweetSentence;
    // Only buckets seen on at least 2 days are trusted for the sentence.
    final trusted = [
      for (var i = 0; i < 4; i++)
        if (sweetSpot[i].days >= 2) i,
    ];
    if (trusted.length >= 2) {
      var best = trusted.first, worst = trusted.first;
      for (final i in trusted) {
        if (sweetSpot[i].rate! > sweetSpot[best].rate!) best = i;
        if (sweetSpot[i].rate! < sweetSpot[worst].rate!) worst = i;
      }
      final bestPct = (sweetSpot[best].rate! * 100).round();
      final worstPct = (sweetSpot[worst].rate! * 100).round();
      sweetSentence = bestPct - worstPct >= 10
          ? 'When you plan ${_sweetSpotPhrases[best]} you finish $bestPct% of them. '
              'At ${_sweetSpotPhrases[worst]}, it ${worst > best ? 'drops' : 'falls'} to $worstPct%.'
          : 'You finish about the same share however many tasks you plan.';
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
      trendWindow: window,
      weekdayAvg: weekdayAvg,
      sweetSpot: sweetSpot,
      sweetSpotSentence: sweetSentence,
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
class SweetSpotBucket {
  final int days;
  final int planned;
  final int done;

  const SweetSpotBucket({
    required this.days,
    required this.planned,
    required this.done,
  });

  double? get rate => planned == 0 ? null : done / planned;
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
