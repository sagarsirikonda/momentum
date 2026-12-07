import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/models/daily_log_model.dart';
import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// What happened on one day: score, tasks (done / not done) and routines
/// (time logged / not logged).
///
/// Past days come from the saved daily log; today is built live from the
/// current tasks and routines (its log is only written at the daily reset).
/// Used inline under the calendar and on the Daily log screen.
class DayDetails extends ConsumerWidget {
  final DateTime date;

  /// Show the date + score header row (the Daily log screen has its own).
  final bool showHeader;

  const DayDetails({super.key, required this.date, this.showHeader = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = _isToday(date) ? _today(ref) : _past(ref);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  _isToday(date)
                      ? 'Today, ${DateFormat('d MMM').format(date)}'
                      : DateFormat('EEEE, d MMM').format(date),
                  style: AppTextStyles.headingSmall,
                ),
              ),
              if (day != null)
                Text.rich(TextSpan(
                  text: 'Score ',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary),
                  children: [
                    TextSpan(
                      text: '${day.score}',
                      style: AppTextStyles.labelLarge
                          .copyWith(color: AppColors.textPrimary),
                    ),
                  ],
                )),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (day == null || day.isEmpty)
          Text(
            _isToday(date)
                ? 'Nothing done yet today.'
                : 'No activity for this day.',
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary),
          )
        else ...[
          if (!showHeader) ...[
            Text('Score ${day.score} / 100',
                style: AppTextStyles.labelMedium
                    .copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 16),
          ],
          for (final t in day.tasks) _TaskLine(task: t),
          if (day.tasks.isNotEmpty && day.routines.isNotEmpty) ...[
            const SizedBox(height: 6),
            const Divider(color: AppColors.border, height: 1, thickness: 1),
            const SizedBox(height: 10),
          ],
          for (final r in day.routines) _RoutineLine(routine: r),
        ],
      ],
    );
  }

  static bool _isToday(DateTime d) => DateUtils.isSameDay(d, DateTime.now());

  _Day? _past(WidgetRef ref) {
    final log = ref.watch(dailyLogsProvider)[DateFormat('yyyy-MM-dd').format(date)];
    if (log == null) return null;
    return _Day(score: log.score, tasks: log.tasks, routines: log.routines);
  }

  _Day _today(WidgetRef ref) {
    final tasks = ref.watch(todayTasksProvider);
    final scheduled = ref.watch(todayRoutinesProvider).map((r) => r.id).toSet();
    final now = DateTime.now();

    // Today's routines, plus any other routine that was logged today.
    final routines = ref
        .watch(routinesProvider)
        .map((r) => DailyLogRoutine(
              id: r.id,
              name: r.name,
              plannedMinutes: r.totalMinutes,
              sessions: r.recentLogs
                  .where((l) => DateUtils.isSameDay(l.date, now))
                  .toList(),
            ))
        .where((r) => scheduled.contains(r.id) || r.sessions.isNotEmpty)
        .toList();

    return _Day(
      score: ref.watch(scoreProvider).today,
      tasks: [
        for (final t in tasks)
          DailyLogTask(
            id: t.id,
            title: t.title,
            completed: t.status == TaskStatus.completed,
          ),
      ],
      routines: routines,
    );
  }
}

class _Day {
  final int score;
  final List<DailyLogTask> tasks;
  final List<DailyLogRoutine> routines;

  const _Day({required this.score, required this.tasks, required this.routines});

  bool get isEmpty => tasks.isEmpty && routines.isEmpty;
}

String _formatMins(int mins) {
  final h = mins ~/ 60;
  final m = mins % 60;
  if (h > 0 && m > 0) return '${h}h ${m}m';
  if (h > 0) return '${h}h';
  return '${m}m';
}

class _TaskLine extends StatelessWidget {
  final DailyLogTask task;

  const _TaskLine({required this.task});

  @override
  Widget build(BuildContext context) {
    final done = task.completed;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? AppColors.accent : Colors.transparent,
              border: done
                  ? null
                  : Border.all(color: AppColors.textSecondary, width: 1.5),
            ),
            child: done
                ? const Icon(Icons.check_rounded,
                    size: 12, color: AppColors.background)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              task.title,
              style: AppTextStyles.bodyMedium.copyWith(
                color: done ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutineLine extends StatelessWidget {
  final DailyLogRoutine routine;

  const _RoutineLine({required this.routine});

  @override
  Widget build(BuildContext context) {
    final logged = routine.sessions.isNotEmpty;
    final times = routine.sessions
        .where((s) => s.actualStart != null && s.actualEnd != null)
        .map((s) => '${s.actualStart!.format()} – ${s.actualEnd!.format()}')
        .join(', ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(routine.name, style: AppTextStyles.bodyMedium),
              ),
              Text(
                logged
                    ? _formatMins(routine.totalLoggedMinutes)
                    : 'Not logged',
                style: AppTextStyles.bodySmall.copyWith(
                  color: logged ? AppColors.success : AppColors.textSecondary,
                ),
              ),
            ],
          ),
          Text(
            [
              'Planned ${_formatMins(routine.plannedMinutes)}',
              if (times.isNotEmpty) times,
            ].join(' · '),
            style: AppTextStyles.caption
                .copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
