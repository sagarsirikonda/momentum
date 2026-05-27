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

class DailyResetService {
  DailyResetService._();
  static final DailyResetService instance = DailyResetService._();

  static const _prefKey = 'last_reset_ms';

  // ── Public entry point ────────────────────────────────────────────────────

  /// Call once on app ready (after auth confirmed).
  /// Returns true if a reset actually ran (caller should navigate to Recovery
  /// and invalidate providers to reload from updated Hive data).
  Future<bool> runIfNeeded({
    required SharedPreferences prefs,
    required UserSettings settings,
  }) async {
    final now = DateTime.now();
    final resetDateTime = _lastResetTime(now, settings);

    final lastResetMs = prefs.getInt(_prefKey);
    final lastReset = lastResetMs != null
        ? DateTime.fromMillisecondsSinceEpoch(lastResetMs)
        : null;

    if (lastReset != null && !lastReset.isBefore(resetDateTime)) return false;

    final tasks = HiveService.instance.getTasks();
    final routines = HiveService.instance.getRoutines();
    final streak =
        HiveService.instance.getStreak() ?? const StreakData();

    await _runReset(
      prefs: prefs,
      settings: settings,
      tasks: tasks,
      routines: routines,
      streak: streak,
      resetDateTime: resetDateTime,
    );

    return true;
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

    final closingDayTasks = tasks.where((t) {
      if (t.addedToday) return t.createdAt.isBefore(resetDateTime);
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

    final logRoutines = routines.map((r) {
      final todaySessions = r.recentLogs.where((l) {
        return l.date.year == closingDate.year &&
            l.date.month == closingDate.month &&
            l.date.day == closingDate.day;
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
    final consistencyPoints =
        (streak.current.clamp(0, 7) / 7.0 * 10).round();
    final closingScore = tasksPoints + routinesPoints + consistencyPoints;

    if (logTasks.isNotEmpty || logRoutines.isNotEmpty) {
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

    // Process carried-over tasks: advance counter or delete at day 3
    for (final task in tasks) {
      if (task.status == TaskStatus.carriedOver) {
        final days = task.carriedDays ?? 1;
        if (days >= 3) {
          await HiveService.instance.deleteTask(task.id);
        } else {
          final updated = task.copyWith(
            carriedDays: days + 1,
            reminderAt: task.reminderAt?.add(const Duration(days: 1)),
          );
          await HiveService.instance.saveTask(updated);
          if (updated.reminderAt != null) {
            await NotificationService.instance
                .scheduleTaskReminder(updated, settings);
          }
        }
      }
    }

    // Process closing-day tasks
    for (final task in closingDayTasks) {
      if (task.status == TaskStatus.completed) {
        await HiveService.instance
            .saveTask(task.copyWith(addedToday: false));
      } else if (task.status == TaskStatus.pending) {
        await HiveService.instance.saveTask(task.copyWith(
          status: TaskStatus.carriedOver,
          addedToday: false,
          clearScheduledDate: true,
          carriedDays: 1,
        ));
      }
    }

    await prefs.setInt(_prefKey, resetDateTime.millisecondsSinceEpoch);

    // ── Recovery engine ───────────────────────────────────────────────────────

    final allRecovery = HiveService.instance.getRecoveryTasks();
    final todayStr = DateFormat('yyyy-MM-dd').format(resetDateTime);
    final dueDateStr = todayStr; // expires at next reset (1-day window)

    // 1. Expire overdue pending recovery tasks
    final nowExpired = allRecovery
        .where((t) =>
            t.status == RecoveryStatus.pending &&
            t.dueDate.compareTo(todayStr) < 0)
        .toList();
    for (final t in nowExpired) {
      await HiveService.instance
          .saveRecoveryTask(t.copyWith(status: RecoveryStatus.expired));
    }

    // 2. Update streak: pause on first expiry, countdown to break on subsequent resets
    final streakAfterExpiry =
        HiveService.instance.getStreak() ?? const StreakData();
    if (nowExpired.isNotEmpty) {
      if (!streakAfterExpiry.isPaused) {
        await HiveService.instance.saveStreak(
          streakAfterExpiry.copyWith(
            isPaused: true,
            pauseReason: 'recovery',
            daysRemaining: 3,
          ),
        );
      }
    } else if (streakAfterExpiry.isPaused) {
      final remaining = (streakAfterExpiry.daysRemaining ?? 1) - 1;
      if (remaining <= 0) {
        await HiveService.instance.saveStreak(
          StreakData(
            current: 0,
            longest: streakAfterExpiry.longest,
          ),
        );
      } else {
        await HiveService.instance.saveStreak(
          streakAfterExpiry.copyWith(daysRemaining: remaining),
        );
      }
    }

    // 3. Evaluate whether to inject new recovery tasks
    final allLogs = HiveService.instance.getAllLogs()
      ..sort((a, b) => a.date.compareTo(b.date));
    final updatedRecovery = HiveService.instance.getRecoveryTasks();
    const engine = RecoveryEngine.instance;

    if (engine.shouldTrigger(
      sortedLogs: allLogs,
      existingRecovery: updatedRecovery,
    )) {
      final severity = engine.calculateSeverity(
        sortedLogs: allLogs,
        tasks: tasks,
        existingRecovery: updatedRecovery,
      );
      final level = engine.levelForSeverity(severity);
      final usedIds = updatedRecovery.map((t) => t.templateId).toSet();
      final templates = engine.selectTemplates(
        level: level,
        excludeTemplateIds: usedIds,
      );
      const uuid = Uuid();
      for (final template in templates) {
        final newTask = RecoveryTask(
          id: uuid.v4(),
          templateId: template.id,
          title: template.title,
          level: template.level,
          category: template.category,
          status: RecoveryStatus.pending,
          assignedDate: todayStr,
          dueDate: dueDateStr,
        );
        await HiveService.instance.saveRecoveryTask(newTask);
      }
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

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
