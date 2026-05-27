import '../models/daily_log_model.dart';
import '../models/recovery_task_model.dart';
import '../models/task_model.dart';
import 'recovery_task_library.dart';

class RecoveryEngine {
  const RecoveryEngine._();
  static const RecoveryEngine instance = RecoveryEngine._();

  static const int _tasksPerSession = 3;

  /// Returns true when recovery tasks should be injected.
  /// Triggers only when:
  ///   - No pending recovery tasks already exist
  ///   - The last 2 daily logs both show < 50% task completion
  ///   - Both logs had at least 1 task scheduled
  bool shouldTrigger({
    required List<DailyLog> sortedLogs,
    required List<RecoveryTask> existingRecovery,
  }) {
    if (existingRecovery.any((t) => t.status == RecoveryStatus.pending)) {
      return false;
    }
    if (sortedLogs.length < 2) return false;

    // Last 2 logs (most recent first)
    final recent = sortedLogs.reversed.take(2).toList();
    for (final log in recent) {
      if (log.tasks.isEmpty) return false;
      final done = log.tasks.where((t) => t.completed).length;
      if (done / log.tasks.length >= 0.5) return false;
    }
    return true;
  }

  /// Severity score drives the recovery level.
  ///
  /// Formula:
  ///   (consecutive_low_task_days × 2)
  ///   + unfinished_high_effort_tasks
  ///   + previously_expired_recovery_tasks
  int calculateSeverity({
    required List<DailyLog> sortedLogs,
    required List<TaskModel> tasks,
    required List<RecoveryTask> existingRecovery,
  }) {
    int score = 0;

    // Count consecutive low-completion days (< 50%)
    int consecutiveLow = 0;
    for (final log in sortedLogs.reversed) {
      if (log.tasks.isEmpty) break;
      final done = log.tasks.where((t) => t.completed).length;
      if (done / log.tasks.length < 0.5) {
        consecutiveLow++;
      } else {
        break;
      }
    }
    score += consecutiveLow * 2;

    // Unfinished high-effort tasks
    final highPending = tasks
        .where((t) =>
            t.effort == TaskEffort.high && t.status == TaskStatus.pending)
        .length;
    score += highPending;

    // Previously expired recovery tasks (failed recoveries raise severity)
    final failedCount =
        existingRecovery.where((t) => t.status == RecoveryStatus.expired).length;
    score += failedCount;

    return score;
  }

  /// Maps severity score to recovery level 1–4.
  int levelForSeverity(int severity) {
    if (severity <= 3) return 1;
    if (severity <= 6) return 2;
    if (severity <= 9) return 3;
    return 4;
  }

  /// Selects recovery task templates for the given level,
  /// excluding templates already assigned to the user.
  /// Returns a shuffled list of up to [_tasksPerSession] templates.
  List<RecoveryTaskTemplate> selectTemplates({
    required int level,
    required Set<String> excludeTemplateIds,
  }) {
    final pool = RecoveryTaskLibrary.forLevel(level)
        .where((t) => !excludeTemplateIds.contains(t.id))
        .toList()
      ..shuffle();
    return pool.take(_tasksPerSession).toList();
  }
}
