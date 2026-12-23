import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/daily_log_model.dart';
import '../models/recovery_task_model.dart';
import '../models/routine_model.dart';
import '../models/streak_model.dart';
import '../models/task_model.dart';
import '../models/user_settings_model.dart';
import 'hive_service.dart';
import 'notification_service.dart';
import 'recovery_engine.dart';
import '../utils/momentum_day.dart';

class DailyResetService {
  DailyResetService._();
  static final DailyResetService instance = DailyResetService._();

  static const _prefKey = 'last_reset_ms';

  // ── Public entry point ────────────────────────────────────────────────────

  /// Call once on app ready (after auth confirmed).
  /// Returns true if at least one reset ran (caller should navigate to Recovery
  /// and invalidate providers to reload from updated Hive data).
  /// Replays ALL missed daily resets in chronological order so that tasks
  /// escalate correctly even when the app was closed for multiple days.
  Future<bool> runIfNeeded({
    required SharedPreferences prefs,
    required UserSettings settings,
  }) async {
    final missed = _missedResetTimes(prefs, DateTime.now(), settings);
    if (missed.isEmpty) return false;

    for (final resetDateTime in missed) {
      await _runReset(
        prefs: prefs,
        settings: settings,
        tasks: HiveService.instance.getTasks(),
        routines: HiveService.instance.getRoutines(),
        streak: HiveService.instance.getStreak() ?? const StreakData(),
        resetDateTime: resetDateTime,
      );
    }

    return true;
  }

  /// Whether a new day started that the app hasn't been opened for yet.
  bool isResetPending(SharedPreferences prefs, UserSettings settings) =>
      _missedResetTimes(prefs, DateTime.now(), settings).isNotEmpty;

  /// Returns every daily reset time that has passed but not yet been processed,
  /// in chronological order. Capped at 30 to avoid runaway catch-up on first
  /// install or very long absences.
  List<DateTime> _missedResetTimes(
    SharedPreferences prefs,
    DateTime now,
    UserSettings settings,
  ) {
    final lastResetMs = prefs.getInt(_prefKey);

    if (lastResetMs == null) {
      // First ever run — process only the most recent past reset.
      final first = _lastResetTime(now, settings);
      return first.isBefore(now) ? [first] : [];
    }

    final lastReset = DateTime.fromMillisecondsSinceEpoch(lastResetMs);
    final result = <DateTime>[];
    var next = lastReset.add(const Duration(days: 1));

    while (next.isBefore(now) && result.length < 30) {
      result.add(next);
      next = next.add(const Duration(days: 1));
    }

    return result;
  }

  // ── Reset logic ───────────────────────────────────────────────────────────

  Future<void> _runReset({
    required SharedPreferences prefs,
    required UserSettings settings,
    required List<TaskModel> tasks,
    required List<RoutineModel> routines,
    required StreakData streak,
    required DateTime resetDateTime,
  }) async {
    final closingDate = resetDateTime.subtract(const Duration(days: 1));
    final closingDateStr = DateFormat('yyyy-MM-dd').format(closingDate);

    // Tasks created after midnight of the reset calendar day are deferred to
    // the next reset — prevents tasks added late at night (e.g. 1 AM before a
    // 2:30 AM reset) from being immediately carried over before the user wakes up.
    final resetMidnight = DateTime(
        resetDateTime.year, resetDateTime.month, resetDateTime.day);

    final closingDayTasks = tasks.where((t) {
      if (t.addedToday) return t.createdAt.isBefore(resetMidnight);
      if (t.scheduledDate != null) {
        final s = t.scheduledDate!;
        return s.year == closingDate.year &&
            s.month == closingDate.month &&
            s.day == closingDate.day;
      }
      return false;
    }).toList();

    final logTasks = closingDayTasks
        .map((t) => DailyLogTask(
              id: t.id,
              title: t.title,
              completed: t.status == TaskStatus.completed,
            ))
        .toList();

    final closingDayRoutines = routines
        .where((r) => r.activeDays.contains(closingDate.weekday))
        .toList();

    final logRoutines = closingDayRoutines.map((r) {
      // A session logged after midnight but before the reset (12:39 AM)
      // belongs to the closing day.
      final todaySessions = r.recentLogs.where((l) {
        final d = momentumDayOf(l.date);
        return d.year == closingDate.year &&
            d.month == closingDate.month &&
            d.day == closingDate.day;
      }).toList();
      return DailyLogRoutine(
        id: r.id,
        name: r.name,
        plannedMinutes: r.totalMinutes,
        sessions: todaySessions,
      );
    }).toList();

    // Tasks: 50 pts max, weighted by effort
    int effortWeight(TaskEffort e) => switch (e) {
          TaskEffort.low => 1,
          TaskEffort.medium => 2,
          TaskEffort.high => 3,
        };
    final totalTaskWeight =
        closingDayTasks.fold(0, (sum, t) => sum + effortWeight(t.effort));
    final earnedTaskWeight = closingDayTasks
        .where((t) => t.status == TaskStatus.completed)
        .fold(0, (sum, t) => sum + effortWeight(t.effort));
    final tasksPoints = totalTaskWeight > 0
        ? ((earnedTaskWeight / totalTaskWeight) * 50).round()
        : 0;

    double routineTotalScore = 0;
    for (final r in logRoutines) {
      final pct = r.plannedMinutes > 0
          ? r.totalLoggedMinutes / r.plannedMinutes
          : (r.totalLoggedMinutes > 0 ? 1.0 : 0.0);
      routineTotalScore += (pct / 0.75).clamp(0.0, 1.0);
    }
    final routinesPoints = logRoutines.isNotEmpty
        ? ((routineTotalScore / logRoutines.length) * 40).round()
        : 0;
    final activityPoints = tasksPoints + routinesPoints;
    final consistencyPoints = activityPoints > 0
        ? (streak.current.clamp(0, 7) / 7.0 * 10).round()
        : 0;
    final closingScore = activityPoints + consistencyPoints;

    // Only save a log when something was actually done that day.
    // Saving a log with all "Not completed" / "Not logged" entries would create
    // false calendar dots and misleading history entries.
    final anyTaskCompleted = logTasks.any((t) => t.completed);
    final anyRoutineLogged = logRoutines.any((r) => r.totalLoggedMinutes > 0);
    if (anyTaskCompleted || anyRoutineLogged) {
      final log = DailyLog(
        date: closingDateStr,
        tasks: logTasks,
        routines: logRoutines,
        score: closingScore,
        streakDay: streak.lastActiveDate == closingDateStr,
        createdAt: DateTime.now(),
      );
      await HiveService.instance.saveLog(log);
    }

    // Process carried-over tasks: advance counter, manage per-task recovery, delete at day 3
    final allRecovery = HiveService.instance.getRecoveryTasks();
    final todayStr = DateFormat('yyyy-MM-dd').format(resetDateTime);
    // Templates of recovery tasks still pending, so one task never gets the
    // same template twice at once. Updated as this reset assigns more. (It
    // used to hold every template ever given, finished ones too, so once a
    // level's templates had all been used, that level stopped assigning.)
    final usedTemplateIds = allRecovery
        .where((r) => r.status == RecoveryStatus.pending)
        .map((r) => r.templateId)
        .toSet();

    // One more carried day for a task that was already carried over:
    // its recovery task steps up a level, and after day 3 the task is removed.
    Future<void> advanceCarried(TaskModel task, int days) async {
      final existingRecovery = allRecovery
          .where((r) =>
              r.sourceTaskId == task.id && r.status == RecoveryStatus.pending)
          .firstOrNull;

      // days == 1 → Level 1, days == 2 → Level 2, days >= 3 → Level 3
      final targetLevel = days >= 3 ? 3 : days;
      if (existingRecovery == null || existingRecovery.level < targetLevel) {
        if (existingRecovery != null) {
          await HiveService.instance.deleteRecoveryTask(existingRecovery.id);
        }
        await _assignRecoveryTask(
          level: targetLevel,
          sourceTaskId: task.id,
          dateStr: todayStr,
          usedTemplateIds: usedTemplateIds,
        );
      }

      await NotificationService.instance.cancelTaskReminder(task.id);
      if (days >= 3) {
        // Task dies after 3 carried days — its Level 3 recovery task remains
        await HiveService.instance.deleteTask(task.id);
      } else {
        // A carried-over task waits quietly: no reminder. It keeps its time
        // of day, so "Add to today" can bring the reminder back.
        await HiveService.instance.saveTask(task.copyWith(
          status: TaskStatus.carriedOver,
          addedToday: false,
          clearScheduledDate: true,
          carriedDays: days + 1,
          reminderAt: _onNewDay(task.reminderAt, resetDateTime),
        ));
      }
    }

    for (final task in tasks) {
      if (task.status != TaskStatus.carriedOver) continue;
      await advanceCarried(task, task.carriedDays ?? 1);
    }

    // Process closing-day tasks
    for (final task in closingDayTasks) {
      if (task.status == TaskStatus.completed) {
        await HiveService.instance.saveTask(
            task.copyWith(addedToday: false, clearCarriedDays: true));
      } else if (task.status == TaskStatus.pending) {
        final carriedBefore = task.carriedDays;
        if (carriedBefore != null) {
          // A carried-over task added to today and not done: it keeps its
          // count, as if it had stayed in carried over.
          await advanceCarried(task, carriedBefore);
          continue;
        }
        // First carry. No reminder while it waits in carried over; it keeps
        // its time of day for "Add to today".
        await NotificationService.instance.cancelTaskReminder(task.id);
        await HiveService.instance.saveTask(task.copyWith(
          status: TaskStatus.carriedOver,
          addedToday: false,
          clearScheduledDate: true,
          carriedDays: 1,
          reminderAt: _onNewDay(task.reminderAt, resetDateTime),
        ));
      }
    }

    await prefs.setInt(_prefKey, resetDateTime.millisecondsSinceEpoch);

    // ── Streak pause / break (refresh recovery data after per-task processing) ─

    final pendingRecovery = HiveService.instance
        .getRecoveryTasks()
        .where((t) => t.status == RecoveryStatus.pending)
        .toList();

    final currentStreak =
        HiveService.instance.getStreak() ?? const StreakData();
    if (pendingRecovery.isNotEmpty && currentStreak.current > 0) {
      if (!currentStreak.isPaused) {
        await HiveService.instance.saveStreak(
          currentStreak.copyWith(
            isPaused: true,
            pauseReason: 'recovery',
            daysRemaining: 3,
          ),
        );
      } else {
        final remaining = (currentStreak.daysRemaining ?? 1) - 1;
        if (remaining <= 0) {
          await HiveService.instance.saveStreak(
            StreakData(current: 0, longest: currentStreak.longest),
          );
        } else {
          await HiveService.instance.saveStreak(
            currentStreak.copyWith(daysRemaining: remaining),
          );
        }
      }
    }
  }

  /// Assigns one recovery task of [level] linked to [sourceTaskId].
  /// Adds the chosen template to [usedTemplateIds] so later assignments in the
  /// same reset don't pick it again.
  Future<void> _assignRecoveryTask({
    required int level,
    required String sourceTaskId,
    required String dateStr,
    required Set<String> usedTemplateIds,
  }) async {
    final templates = RecoveryEngine.instance.selectTemplates(
      level: level,
      excludeTemplateIds: usedTemplateIds,
    );
    for (final tmpl in templates) {
      usedTemplateIds.add(tmpl.id);
      await HiveService.instance.saveRecoveryTask(RecoveryTask(
        id: const Uuid().v4(),
        templateId: tmpl.id,
        title: tmpl.title,
        level: tmpl.level,
        category: tmpl.category,
        status: RecoveryStatus.pending,
        assignedDate: dateStr,
        dueDate: dateStr,
        sourceTaskId: sourceTaskId,
      ));
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  /// A carried task's reminder: the same time of day, on the day this reset
  /// opens. Anchored to the reset day (not "+1 day" from the old value) so it
  /// can't fall behind, even when several missed resets are replayed at once.
  /// Times already past are skipped by scheduleTaskReminder.
  static DateTime? _onNewDay(DateTime? reminder, DateTime resetDateTime) {
    if (reminder == null) return null;
    return DateTime(resetDateTime.year, resetDateTime.month,
        resetDateTime.day, reminder.hour, reminder.minute);
  }

  DateTime _lastResetTime(DateTime now, UserSettings settings) {
    final todayReset = DateTime(
      now.year,
      now.month,
      now.day,
      settings.dailyResetHour,
      settings.dailyResetMinute,
    );
    if (now.isAfter(todayReset)) return todayReset;
    return todayReset.subtract(const Duration(days: 1));
  }
}
