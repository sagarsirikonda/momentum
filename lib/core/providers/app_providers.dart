import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/daily_log_model.dart';
import '../models/recovery_task_model.dart';
import '../models/repeat_template_model.dart';
import '../models/routine_model.dart';
import '../models/streak_model.dart';
import '../models/task_model.dart';
import '../models/user_settings_model.dart';
import '../services/hive_service.dart';
import '../services/home_widget_service.dart';
import '../services/notification_service.dart';
import '../utils/momentum_day.dart';

// ── SharedPreferences (injected from main) ───────────────────────────────────

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

// ── Auth state ───────────────────────────────────────────────────────────────

final currentUserProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

// ── Onboarding / login flags (SharedPreferences) ─────────────────────────────

final onboardingCompleteProvider = StateProvider<bool>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return prefs.getBool('onboarding_complete') ?? false;
});

final isLoggedInProvider = StateProvider<bool>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return prefs.getBool('is_logged_in') ?? false;
});

// ── No-op helper ──────────────────────────────────────────────────────────────

void _noop() {}

// ── User Settings ─────────────────────────────────────────────────────────────

class UserSettingsNotifier extends StateNotifier<UserSettings> {
  UserSettingsNotifier() : super(_loadAndMigrate()) {
    // Persist migration if it changed the stored values
    final stored = HiveService.instance.getSettings();
    if (stored != null && stored != state) {
      HiveService.instance.saveSettings(state);
    }
  }

  static UserSettings _loadAndMigrate() {
    final s = HiveService.instance.getSettings() ?? const UserSettings();
    // Migrate old default window (9:00 AM–6:00 PM) to new default (6:30 AM–12:30 AM)
    if (s.notificationStartHour == 9 &&
        s.notificationStartMinute == 0 &&
        s.notificationEndHour == 18 &&
        s.notificationEndMinute == 0) {
      return s.copyWith(
        notificationStartHour: 6,
        notificationStartMinute: 30,
        notificationEndHour: 0,
        notificationEndMinute: 30,
      );
    }
    return s;
  }

  Future<void> _save() async {
    await HiveService.instance.saveSettings(state);
  }

  void setTasksPerDay(int count) {
    state = state.copyWith(tasksPerDay: count);
    _save();
  }

  void setNotificationsEnabled(bool enabled) {
    state = state.copyWith(notificationsEnabled: enabled);
    _save();
  }

  void setNotificationHours(
      int startHour, int startMinute, int endHour, int endMinute) {
    state = state.copyWith(
      notificationStartHour: startHour,
      notificationStartMinute: startMinute,
      notificationEndHour: endHour,
      notificationEndMinute: endMinute,
    );
    _save();
  }

  void setNotificationDays(Set<int> days) {
    state = state.copyWith(notificationDays: days);
    _save();
  }

  void setDailyReset(int hour, int minute) {
    state = state.copyWith(dailyResetHour: hour, dailyResetMinute: minute);
    _save();
  }

  void setPartialCompletion(bool value) {
    state = state.copyWith(partialCompletion: value);
    _save();
  }

  void setNotificationTiming(NotificationTiming timing) {
    state = state.copyWith(notificationTiming: timing);
    _save();
  }

  void setNotificationTone(NotificationTone tone) {
    state = state.copyWith(notificationTone: tone);
    _save();
  }

  void toggleTaskReminders() {
    state = state.copyWith(taskReminders: !state.taskReminders);
    _save();
  }

  void toggleRoutineReminders() {
    state = state.copyWith(routineReminders: !state.routineReminders);
    _save();
  }

  void toggleRecoveryNotifications() {
    state = state.copyWith(recoveryNotifications: !state.recoveryNotifications);
    _save();
  }
}

final userSettingsProvider =
    StateNotifierProvider<UserSettingsNotifier, UserSettings>(
  (ref) => UserSettingsNotifier(),
);

// ── Tasks ─────────────────────────────────────────────────────────────────────

class TasksNotifier extends StateNotifier<List<TaskModel>> {
  TasksNotifier({
    required void Function() onActive,
    required void Function() onRevoke,
  })  : _onActive = onActive,
        _onRevoke = onRevoke,
        _active = true,
        super(HiveService.instance.getTasks());

  TasksNotifier.empty()
      : _onActive = _noop,
        _onRevoke = _noop,
        _active = false,
        super([]);

  final void Function() _onActive;
  final void Function() _onRevoke;
  final bool _active;

  Future<void> addTask(TaskModel task) async {
    if (!_active) return;
    state = [...state, task]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    await HiveService.instance.saveTask(task);
  }

  Future<void> updateTask(TaskModel task) async {
    if (!_active) return;
    state = state.map((t) => t.id == task.id ? task : t).toList();
    await HiveService.instance.saveTask(task);
  }

  Future<void> deleteTask(String id) async {
    if (!_active) return;
    state = state.where((t) => t.id != id).toList();
    await HiveService.instance.deleteTask(id);
    // A deleted task must not keep reminding.
    await NotificationService.instance.cancelTaskReminder(id);
  }

  /// Undo of a delete: puts the task back and its reminder too, if still ahead.
  Future<void> restoreTask(TaskModel task) async {
    if (!_active || state.any((t) => t.id == task.id)) return;
    await addTask(task);
    final reminder = task.reminderAt;
    // Carried-over tasks don't remind; only today's pending ones do.
    if (task.status == TaskStatus.pending &&
        reminder != null &&
        reminder.isAfter(DateTime.now())) {
      await NotificationService.instance.scheduleTaskReminder(
          task, HiveService.instance.getSettings() ?? const UserSettings());
    }
  }

  /// Puts [task] in place exactly as given (added if it isn't there) and lines
  /// its reminders up with it. Voice uses this for its changes and for Undo.
  /// [streak] re-checks today's streak, as ticking a task does.
  Future<void> applyVersion(TaskModel task, {bool streak = false}) async {
    if (!_active) return;
    if (state.any((t) => t.id == task.id)) {
      await updateTask(task);
    } else {
      await addTask(task);
    }
    await NotificationService.instance.cancelTaskReminder(task.id);
    final reminder = task.reminderAt;
    if (task.status == TaskStatus.pending &&
        reminder != null &&
        reminder.isAfter(DateTime.now())) {
      await NotificationService.instance.scheduleTaskReminder(
          task, HiveService.instance.getSettings() ?? const UserSettings());
    }
    if (streak) _evaluateStreak();
  }

  Future<void> clearAll() async {
    if (!_active) return;
    state = [];
    await HiveService.instance.clearTasks();
  }

  List<TaskModel> _todayTasks() {
    final today = momentumToday();
    return state.where((t) {
      if (t.addedToday) return true;
      if (t.scheduledDate != null) {
        final s = t.scheduledDate!;
        return s.year == today.year &&
            s.month == today.month &&
            s.day == today.day;
      }
      return false;
    }).toList();
  }

  void _evaluateStreak() {
    if (!_active) return;
    final todayTasks = _todayTasks();
    if (todayTasks.isEmpty) return;
    final completed =
        todayTasks.where((t) => t.status == TaskStatus.completed).length;
    if (completed / todayTasks.length >= 0.7) {
      _onActive();
    } else {
      _onRevoke();
    }
  }

  Future<void> toggleComplete(String id) async {
    final task = state.firstWhere((t) => t.id == id,
        orElse: () => throw StateError('Task $id not found'));
    final done = task.status != TaskStatus.completed;
    await updateTask(task.copyWith(
      status: done ? TaskStatus.completed : TaskStatus.pending,
      completedAt: done ? DateTime.now() : null,
      clearCompletedAt: !done,
    ));
    if (done) NotificationService.instance.cancelTaskReminder(id);
    _evaluateStreak();
  }

  /// "Done" on a reminder notification: completes the task at the time the
  /// button was tapped. Ignored if it was completed or removed meanwhile.
  Future<void> completeFromReminder(String id, DateTime at) async {
    final task = state.where((t) => t.id == id).firstOrNull;
    if (task == null || task.status != TaskStatus.pending) return;
    await updateTask(task.copyWith(
      status: TaskStatus.completed,
      completedAt: at,
    ));
    await NotificationService.instance.cancelTaskReminder(id);
    _evaluateStreak();
  }

  /// A done task un-ticked on a home screen widget: back to pending, like
  /// un-ticking it in the app. Ignored if it isn't done any more.
  Future<void> uncompleteFromWidget(String id) async {
    final task = state.where((t) => t.id == id).firstOrNull;
    if (task == null || task.status != TaskStatus.completed) return;
    await updateTask(task.copyWith(
      status: TaskStatus.pending,
      clearCompletedAt: true,
    ));
    _evaluateStreak();
  }

  /// "Snooze 15m" on a reminder notification: the task's reminder moves to
  /// [at] (15 minutes after the tap) and its reminders are scheduled from there.
  Future<void> snoozeReminder(String id, DateTime at) async {
    final task = state.where((t) => t.id == id).firstOrNull;
    if (task == null || task.status != TaskStatus.pending) return;
    final updated = task.copyWith(reminderAt: at);
    await updateTask(updated);
    if (at.isAfter(DateTime.now())) {
      await NotificationService.instance.cancelTaskReminder(id);
      await NotificationService.instance.scheduleTaskReminder(
          updated, HiveService.instance.getSettings() ?? const UserSettings());
    }
  }

  Future<void> completeRecovery(String id) async {
    final task = state.firstWhere((t) => t.id == id,
        orElse: () => throw StateError('Task $id not found'));
    await updateTask(task.copyWith(
      status: TaskStatus.recovered,
      completedAt: DateTime.now(),
    ));
    NotificationService.instance.cancelTaskReminder(id);
  }

  /// Moves a carried-over task to a future [date] as a normal scheduled task.
  /// Its old reminder (for a day that has passed) is dropped.
  Future<void> scheduleForDate(String id, DateTime date) async {
    final task = state.firstWhere((t) => t.id == id,
        orElse: () => throw StateError('Task $id not found'));
    await updateTask(task.copyWith(
      status: TaskStatus.pending,
      addedToday: false,
      scheduledDate: DateTime(date.year, date.month, date.day),
      clearCarriedDays: true,
      clearReminderAt: true,
    ));
    NotificationService.instance.cancelTaskReminder(id);
  }

  Future<void> bringToToday(String id) async {
    final task = state.firstWhere((t) => t.id == id,
        orElse: () => throw StateError('Task $id not found'));
    // Keep the reminder's time of day, on today. Only a time that has already
    // passed is dropped (it used to be cancelled unconditionally).
    final now = DateTime.now();
    final old = task.reminderAt;
    final reminder = old == null
        ? null
        : DateTime(now.year, now.month, now.day, old.hour, old.minute);
    // Keeps its carried-day count: if it isn't done today, the reset counts
    // another carried day instead of starting over at day 1.
    final updated = task.copyWith(
      status: TaskStatus.pending,
      addedToday: true,
      clearScheduledDate: true,
      reminderAt: reminder,
      clearReminderAt: reminder == null,
    );
    await updateTask(updated);
    await NotificationService.instance.cancelTaskReminder(id);
    if (reminder != null && reminder.isAfter(now)) {
      await NotificationService.instance.scheduleTaskReminder(
          updated, HiveService.instance.getSettings() ?? const UserSettings());
    }
  }
}

final tasksProvider =
    StateNotifierProvider<TasksNotifier, List<TaskModel>>((ref) {
  final uid = ref.watch(currentUserProvider).value?.uid ??
      FirebaseAuth.instance.currentUser?.uid;
  if (uid == null || uid.isEmpty) return TasksNotifier.empty();
  return TasksNotifier(
    onActive: () => ref.read(streakProvider.notifier).markActiveToday(),
    onRevoke: () => ref.read(streakProvider.notifier).revokeToday(),
  );
});

final todayTasksProvider = Provider<List<TaskModel>>((ref) {
  final tasks = ref.watch(tasksProvider);
  final today = momentumToday();
  return tasks.where((t) {
    if (t.addedToday) return true;
    if (t.scheduledDate != null) {
      final s = t.scheduledDate!;
      return s.year == today.year &&
          s.month == today.month &&
          s.day == today.day;
    }
    return false;
  }).toList();
});

/// Normalises a task title for duplicate checks: trimmed, inner whitespace
/// collapsed, lower-cased. "  Calling  Mom " == "calling mom".
String normalizeTaskTitle(String title) =>
    title.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// True when [todayTasks] already contains a task whose title matches [title]
/// (see [normalizeTaskTitle]). [excludeId] skips the task being edited.
bool hasDuplicateTodayTask(
  List<TaskModel> todayTasks,
  String title, {
  String? excludeId,
}) {
  final key = normalizeTaskTitle(title);
  return todayTasks
      .any((t) => t.id != excludeId && normalizeTaskTitle(t.title) == key);
}

/// The active routine named like [name] (see [normalizeTaskTitle]), if any.
/// [excludeId] skips the routine being edited.
RoutineModel? activeRoutineNamed(List<RoutineModel> routines, String name,
    {String? excludeId}) {
  final key = normalizeTaskTitle(name);
  return routines
      .where((r) => r.id != excludeId && normalizeTaskTitle(r.name) == key)
      .firstOrNull;
}

/// The most recently deleted routine named like [name], if any.
RoutineModel? archivedRoutineNamed(String name) {
  final key = normalizeTaskTitle(name);
  final matches = HiveService.instance
      .getArchivedRoutines()
      .where((r) => normalizeTaskTitle(r.name) == key)
      .toList()
    ..sort((a, b) => b.archivedAt!.compareTo(a.archivedAt!));
  return matches.firstOrNull;
}

final upcomingTasksProvider = Provider<List<TaskModel>>((ref) {
  final tasks = ref.watch(tasksProvider);
  final todayKey = momentumToday();
  return tasks
      .where((t) =>
          t.scheduledDate != null &&
          DateTime(t.scheduledDate!.year, t.scheduledDate!.month,
                  t.scheduledDate!.day)
              .isAfter(todayKey) &&
          t.status != TaskStatus.completed)
      .toList()
    ..sort((a, b) => a.scheduledDate!.compareTo(b.scheduledDate!));
});

final carriedOverTasksProvider = Provider<List<TaskModel>>((ref) {
  final tasks = ref.watch(tasksProvider);
  return tasks.where((t) => t.status == TaskStatus.carriedOver).toList();
});

// ── Routines ──────────────────────────────────────────────────────────────────

class RoutinesNotifier extends StateNotifier<List<RoutineModel>> {
  RoutinesNotifier()
      : _active = true,
        super(HiveService.instance.getRoutines());

  RoutinesNotifier.empty()
      : _active = false,
        super([]);

  final bool _active;

  Future<void> addRoutine(RoutineModel routine) async {
    if (!_active) return;
    state = [...state, routine]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    await HiveService.instance.saveRoutine(routine);
  }

  Future<void> updateRoutine(RoutineModel routine) async {
    if (!_active) return;
    state = state.map((r) => r.id == routine.id ? routine : r).toList();
    await HiveService.instance.saveRoutine(routine);
  }

  /// "Delete": hides the routine everywhere but keeps its history, so a
  /// routine added later with the same name can continue it.
  Future<void> deleteRoutine(String id) async {
    if (!_active) return;
    final routine = state.where((r) => r.id == id).firstOrNull;
    state = state.where((r) => r.id != id).toList();
    if (routine != null) {
      await HiveService.instance
          .saveRoutine(routine.copyWith(archivedAt: DateTime.now()));
    }
    await NotificationService.instance.cancelRoutineReminder(id);
  }

  /// Brings a deleted routine back with the new [settings] (name, times, days,
  /// minutes), keeping its id, start date and logged sessions.
  Future<RoutineModel?> continueRoutine(
      String archivedId, RoutineModel settings) async {
    if (!_active) return null;
    final old = HiveService.instance
        .getArchivedRoutines()
        .where((r) => r.id == archivedId)
        .firstOrNull;
    if (old == null) return null;
    final restored = RoutineModel(
      id: old.id,
      name: settings.name,
      durationHours: settings.durationHours,
      durationMinutes: settings.durationMinutes,
      plannedStart: settings.plannedStart,
      plannedEnd: settings.plannedEnd,
      recentLogs: old.recentLogs,
      createdAt: old.createdAt,
      activeDays: settings.activeDays,
    );
    await addRoutine(restored);
    return restored;
  }

  Future<void> clearAll() async {
    if (!_active) return;
    state = [];
    await HiveService.instance.clearRoutines();
  }

  Future<void> logTime(String id, RoutineLog log) async {
    final routine = state.firstWhere((r) => r.id == id,
        orElse: () => throw StateError('Routine $id not found'));
    await updateRoutine(
        routine.copyWith(recentLogs: [...routine.recentLogs, log]));
  }

  Future<void> deleteRoutineLog(String id, RoutineLog log) async {
    final routine = state.firstWhere((r) => r.id == id,
        orElse: () => throw StateError('Routine $id not found'));
    final idx = routine.recentLogs.indexOf(log);
    if (idx < 0) return;
    final newLogs = List<RoutineLog>.from(routine.recentLogs)..removeAt(idx);
    await updateRoutine(routine.copyWith(recentLogs: newLogs));
  }
}

final routinesProvider =
    StateNotifierProvider<RoutinesNotifier, List<RoutineModel>>((ref) {
  final uid = ref.watch(currentUserProvider).value?.uid ??
      FirebaseAuth.instance.currentUser?.uid;
  if (uid == null || uid.isEmpty) return RoutinesNotifier.empty();
  return RoutinesNotifier();
});

// ── Streak ────────────────────────────────────────────────────────────────────

class StreakNotifier extends StateNotifier<StreakData> {
  StreakNotifier()
      : super(HiveService.instance.getStreak() ?? const StreakData());

  Future<void> markActiveToday() async {
    final today = momentumTodayKey();
    if (state.lastActiveDate == today) return;

    final t = momentumToday();
    final yesterday = DateFormat('yyyy-MM-dd')
        .format(DateTime(t.year, t.month, t.day - 1));

    final int newCurrent =
        state.lastActiveDate == yesterday ? state.current + 1 : 1;
    final int newLongest =
        newCurrent > state.longest ? newCurrent : state.longest;

    final newState = state.copyWith(
      current: newCurrent,
      longest: newLongest,
      lastActiveDate: today,
      isPaused: false,
    );
    state = newState;
    await HiveService.instance.saveStreak(newState);
  }

  /// Streak as it was right before the last [unpause], so an undo can restore
  /// the pause (reason + remaining days). In-memory only.
  StreakData? _beforeUnpause;

  Future<void> unpause() async {
    if (!state.isPaused) return;
    _beforeUnpause = state;
    final newState = state.copyWith(
        isPaused: false, clearPauseReason: true, clearDaysRemaining: true);
    state = newState;
    await HiveService.instance.saveStreak(newState);
  }

  /// Restores the pause removed by the last [unpause] — used when a recovery
  /// task is unchecked after all of them had been completed.
  Future<void> restorePause() async {
    final before = _beforeUnpause;
    _beforeUnpause = null;
    if (before == null || state.isPaused) return;
    final newState = state.copyWith(
      isPaused: true,
      pauseReason: before.pauseReason,
      daysRemaining: before.daysRemaining,
    );
    state = newState;
    await HiveService.instance.saveStreak(newState);
  }

  Future<void> revokeToday() async {
    final today = momentumTodayKey();
    if (state.lastActiveDate != today) return;
    final newCurrent = (state.current - 1).clamp(0, 999);
    final t = momentumToday();
    final String? newLastActive = newCurrent > 0
        ? DateFormat('yyyy-MM-dd').format(DateTime(t.year, t.month, t.day - 1))
        : null;
    final newState = StreakData(
      current: newCurrent,
      longest: state.longest,
      lastActiveDate: newLastActive,
      isPaused: state.isPaused,
      pauseReason: state.pauseReason,
      daysRemaining: state.daysRemaining,
    );
    state = newState;
    await HiveService.instance.saveStreak(newState);
  }
}

final todayRoutinesProvider = Provider<List<RoutineModel>>((ref) {
  final today = momentumToday().weekday; // 1=Mon..7=Sun
  return ref
      .watch(routinesProvider)
      .where((r) => r.activeDays.contains(today))
      .toList();
});

final streakProvider = StateNotifierProvider<StreakNotifier, StreakData>((ref) {
  final uid = ref.watch(currentUserProvider).value?.uid;
  if (uid == null || uid.isEmpty) return StreakNotifier();
  return StreakNotifier();
});

// ── Scores ────────────────────────────────────────────────────────────────────

class ScoreState {
  final int today;
  final int total;
  final int tasksPoints;
  final int routinesPoints;
  final int consistencyPoints;
  final int recoveryPoints;
  final List<int> recentDays;
  final double weeklyAverage;
  final double monthlyAverage;

  const ScoreState({
    this.today = 0,
    this.total = 100,
    this.tasksPoints = 0,
    this.routinesPoints = 0,
    this.consistencyPoints = 0,
    this.recoveryPoints = 0,
    this.recentDays = const [],
    this.weeklyAverage = 0,
    this.monthlyAverage = 0,
  });
}

final scoreProvider = Provider<ScoreState>((ref) {
  final todayTasks = ref.watch(todayTasksProvider);
  // Only routines scheduled today, as in the score saved at the daily reset.
  final routines = ref.watch(todayRoutinesProvider);
  final streak = ref.watch(streakProvider);
  final recoveryTasks = ref.watch(recoveryTasksProvider);

  // Tasks: 50 pts max, weighted by effort (low=1, medium=2, high=3)
  int tasksPoints = 0;
  if (todayTasks.isNotEmpty) {
    int effortWeight(TaskEffort e) => switch (e) {
          TaskEffort.low => 1,
          TaskEffort.medium => 2,
          TaskEffort.high => 3,
        };
    final totalWeight =
        todayTasks.fold(0, (sum, t) => sum + effortWeight(t.effort));
    if (totalWeight > 0) {
      final earnedWeight = todayTasks
          .where((t) => t.status == TaskStatus.completed)
          .fold(0, (sum, t) => sum + effortWeight(t.effort));
      tasksPoints = ((earnedWeight / totalWeight) * 50).round();
    }
  }

  // Routines: 40 pts max
  int routinesPoints = 0;
  if (routines.isNotEmpty) {
    double totalScore = 0;
    for (final r in routines) {
      final loggedMins = r.recentLogs
          .where((l) => happenedMomentumToday(l.date))
          .fold(0, (sum, l) => sum + l.minutesLogged);
      final planned = r.totalMinutes;
      final pct =
          planned > 0 ? loggedMins / planned : (loggedMins > 0 ? 1.0 : 0.0);
      totalScore += (pct / 0.75).clamp(0.0, 1.0);
    }
    routinesPoints = ((totalScore / routines.length) * 40).round();
  }

  // Consistency: 10 pts max, caps at 7-day streak.
  // Only awarded when there is actual activity today (tasks or routines scored),
  // so that just having a streak doesn't inflate a day with zero work.
  final activityPoints = tasksPoints + routinesPoints;
  final consistencyPoints =
      activityPoints > 0 ? (streak.current.clamp(0, 7) / 7.0 * 10).round() : 0;

  // Recovery bonus: points per completed task today, capped at 5
  final todayStr = momentumTodayKey();
  final rawRecovery = recoveryTasks
      .where((t) =>
          t.status == RecoveryStatus.completed &&
          t.completedAt != null &&
          momentumTodayKey(t.completedAt!) == todayStr)
      .fold(0, (sum, t) => sum + t.points);
  final recoveryPoints = rawRecovery.clamp(0, 5);

  return ScoreState(
    today: activityPoints + consistencyPoints + recoveryPoints,
    total: 100,
    tasksPoints: tasksPoints,
    routinesPoints: routinesPoints,
    consistencyPoints: consistencyPoints,
    recoveryPoints: recoveryPoints,
  );
});

// ── Recovery Tasks ────────────────────────────────────────────────────────────

class RecoveryTasksNotifier extends StateNotifier<List<RecoveryTask>> {
  RecoveryTasksNotifier({
    required void Function() onAllCompleted,
    required void Function() onReopened,
  })  : _onAllCompleted = onAllCompleted,
        _onReopened = onReopened,
        super(HiveService.instance.getRecoveryTasks());

  RecoveryTasksNotifier.empty()
      : _onAllCompleted = _noop,
        _onReopened = _noop,
        super([]);

  final void Function() _onAllCompleted;
  final void Function() _onReopened;

  Future<void> reload() async {
    state = HiveService.instance.getRecoveryTasks();
  }

  Future<void> completeTask(String id) async {
    final task = state.firstWhere((t) => t.id == id,
        orElse: () => throw StateError('Recovery task $id not found'));
    final updated = task.copyWith(
      status: RecoveryStatus.completed,
      completedAt: DateTime.now(),
    );
    final newState = state.map((t) => t.id == id ? updated : t).toList();
    state = newState;
    await HiveService.instance.saveRecoveryTask(updated);

    final stillPending =
        newState.any((t) => t.status == RecoveryStatus.pending);
    if (!stillPending) _onAllCompleted();
  }

  /// Undo a completion: back to pending, completion time cleared (which also
  /// removes its points from today's score).
  Future<void> uncompleteTask(String id) async {
    final task = state.where((t) => t.id == id).firstOrNull;
    if (task == null || task.status != RecoveryStatus.completed) return;
    final wasAllDone = !state.any((t) => t.status == RecoveryStatus.pending);
    final updated = task.copyWith(
      status: RecoveryStatus.pending,
      clearCompletedAt: true,
    );
    state = state.map((t) => t.id == id ? updated : t).toList();
    await HiveService.instance.saveRecoveryTask(updated);

    if (wasAllDone) _onReopened();
  }

  Future<void> clearAll() async {
    state = [];
    await HiveService.instance.clearRecoveryTasks();
  }
}

final recoveryTasksProvider =
    StateNotifierProvider<RecoveryTasksNotifier, List<RecoveryTask>>((ref) {
  final uid = ref.watch(currentUserProvider).value?.uid ??
      FirebaseAuth.instance.currentUser?.uid;
  if (uid == null || uid.isEmpty) return RecoveryTasksNotifier.empty();
  return RecoveryTasksNotifier(
    onAllCompleted: () => ref.read(streakProvider.notifier).unpause(),
    onReopened: () => ref.read(streakProvider.notifier).restorePause(),
  );
});

/// Only tasks still needing action (pending, not yet due).
final activeRecoveryTasksProvider = Provider<List<RecoveryTask>>((ref) {
  return ref
      .watch(recoveryTasksProvider)
      .where((t) => t.status == RecoveryStatus.pending)
      .toList();
});

/// Pending tasks + tasks completed today — shown in Today view until daily reset.
final visibleRecoveryTasksProvider = Provider<List<RecoveryTask>>((ref) {
  final today = momentumTodayKey();
  return ref.watch(recoveryTasksProvider).where((t) {
    if (t.status == RecoveryStatus.pending) return true;
    if (t.status == RecoveryStatus.completed && t.completedAt != null) {
      return momentumTodayKey(t.completedAt!) == today;
    }
    return false;
  }).toList();
});

// ── Navigation Tab ────────────────────────────────────────────────────────────

final activeTabProvider = StateProvider<int>((ref) => 0);

// ── Logging overlay ───────────────────────────────────────────────────────────

final expandedRoutineIdProvider = StateProvider<String?>((ref) => null);

// ── UUID helper ───────────────────────────────────────────────────────────────

const _uuid = Uuid();
String newId() => _uuid.v4();

// ── Daily Logs ────────────────────────────────────────────────────────────────

class DailyLogsNotifier extends StateNotifier<Map<String, DailyLog>> {
  DailyLogsNotifier()
      : super({
          for (final log in HiveService.instance.getAllLogs()) log.date: log
        });

  Future<void> writeLog(DailyLog log) async {
    state = {...state, log.date: log};
    await HiveService.instance.saveLog(log);
  }
}

final dailyLogsProvider =
    StateNotifierProvider<DailyLogsNotifier, Map<String, DailyLog>>(
  (ref) => DailyLogsNotifier(),
);

/// Returns all logs whose date falls within [start, end] (inclusive).
final logsForRangeProvider =
    FutureProvider.family<List<DailyLog>, ({String start, String end})>(
  (ref, params) async {
    final logs = ref.watch(dailyLogsProvider);
    return logs.values
        .where((l) =>
            l.date.compareTo(params.start) >= 0 &&
            l.date.compareTo(params.end) <= 0)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  },
);

// ── Repeat Templates ──────────────────────────────────────────────────────────

class RepeatTemplatesNotifier extends StateNotifier<List<RepeatTemplate>> {
  RepeatTemplatesNotifier() : super(HiveService.instance.getRepeatTemplates());

  Future<void> addTemplate(RepeatTemplate t) async {
    state = [...state, t];
    await HiveService.instance.saveRepeatTemplate(t);
  }

  Future<void> updateTemplate(RepeatTemplate t) async {
    state = state.map((x) => x.id == t.id ? t : x).toList();
    await HiveService.instance.saveRepeatTemplate(t);
  }

  Future<void> deleteTemplate(String id) async {
    state = state.where((t) => t.id != id).toList();
    await HiveService.instance.deleteRepeatTemplate(id);
  }
}

final repeatTemplatesProvider =
    StateNotifierProvider<RepeatTemplatesNotifier, List<RepeatTemplate>>(
  (ref) => RepeatTemplatesNotifier(),
);

// Tracks today's suggestion decisions reactively so the UI updates immediately.
final todaySuggestionStateProvider = StateProvider<Map<String, String>>((ref) {
  return HiveService.instance.getSuggestionState(momentumTodayKey());
});

// Templates that match today's weekday and have not yet been acted on.
final pendingSuggestionsProvider = Provider<List<RepeatTemplate>>((ref) {
  final templates = ref.watch(repeatTemplatesProvider);
  final state = ref.watch(todaySuggestionStateProvider);
  final weekday = momentumToday().weekday;
  return templates.where((t) {
    if (t.isPaused) return false;
    if (!t.matchesWeekday(weekday)) return false;
    if (state.containsKey(t.id)) return false;
    return true;
  }).toList();
});

// ── Home screen widgets ───────────────────────────────────────────────────────

/// Keeps the Android home screen widgets in sync. Watched once by MomentumApp;
/// any change to today's tasks, routines, streak or score re-writes the
/// widget snapshot (see HomeWidgetService).
final homeWidgetSyncProvider = Provider<void>((ref) {
  final user =
      ref.watch(currentUserProvider).value ?? FirebaseAuth.instance.currentUser;
  final score = ref.watch(scoreProvider);
  HomeWidgetService.instance.schedule(WidgetSnapshotInput(
    signedIn: user != null,
    todayTasks: ref.watch(todayTasksProvider),
    todayRoutines: ref.watch(todayRoutinesProvider),
    allRoutines: ref.watch(routinesProvider),
    carriedCount: ref.watch(carriedOverTasksProvider).length,
    settings: ref.watch(userSettingsProvider),
    streak: ref.watch(streakProvider),
    routinesPoints: score.routinesPoints,
    recoveryPoints: score.recoveryPoints,
  ));
});

// ── Actions tapped outside the app ────────────────────────────────────────────

bool _applyingPendingActions = false;

/// Applies Done / Snooze / un-tick from reminder notifications and home screen
/// widgets (queued by background handlers) through the normal task logic.
/// [read] is `ref.read` or a ProviderContainer's `read`.
Future<void> applyPendingTaskActions(
    T Function<T>(ProviderListenable<T>) read) async {
  if (_applyingPendingActions) return;
  _applyingPendingActions = true;
  try {
    final actions = await NotificationService.takePendingActions(
        read(sharedPreferencesProvider));
    if (actions.isEmpty) return;
    final tasks = read(tasksProvider.notifier);
    for (final a in actions) {
      if (a.action == 'done') {
        await tasks.completeFromReminder(a.taskId, a.at);
      } else if (a.action == 'snooze') {
        await tasks.snoozeReminder(a.taskId, a.at);
      } else if (a.action == 'undo') {
        await tasks.uncompleteFromWidget(a.taskId);
      }
    }
  } finally {
    _applyingPendingActions = false;
  }
}
