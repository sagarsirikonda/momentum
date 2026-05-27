import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/daily_log_model.dart';
import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

class LogSheetScreen extends ConsumerWidget {
  final DateTime date;

  const LogSheetScreen({super.key, required this.date});

  bool get _isToday {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  String get _formattedDate =>
      DateFormat('EEEE, d MMMM').format(date);

  String get _dateKey => DateFormat('yyyy-MM-dd').format(date);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Daily log',
              style: AppTextStyles.labelLarge
                  .copyWith(color: AppColors.textSecondary),
            ),
            Text(
              _formattedDate,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: _isToday
            ? _TodayLogBody(dateKey: _dateKey)
            : _PastLogBody(dateKey: _dateKey),
      ),
    );
  }
}

// ── Today: derive live from providers ────────────────────────────────────────

class _TodayLogBody extends ConsumerWidget {
  final String dateKey;

  const _TodayLogBody({required this.dateKey});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(todayTasksProvider);
    final routines = ref.watch(routinesProvider);
    final score = ref.watch(scoreProvider);

    final now = DateTime.now();
    final logRoutines = routines.map((r) {
      final todaySessions = r.recentLogs.where((l) {
        return l.date.year == now.year &&
            l.date.month == now.month &&
            l.date.day == now.day;
      }).toList();
      return DailyLogRoutine(
        id: r.id,
        name: r.name,
        plannedMinutes: r.totalMinutes,
        sessions: todaySessions,
      );
    }).toList();

    final logTasks = tasks
        .map((t) => DailyLogTask(
              id: t.id,
              title: t.title,
              completed: t.status == TaskStatus.completed,
            ))
        .toList();

    if (logTasks.isEmpty && logRoutines.isEmpty) {
      return _EmptyState();
    }

    return _LogContent(
      tasks: logTasks,
      routines: logRoutines,
      score: score.today,
    );
  }
}

// ── Past date: read from Firestore log doc ────────────────────────────────────

class _PastLogBody extends ConsumerWidget {
  final String dateKey;

  const _PastLogBody({required this.dateKey});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logAsync = ref.watch(logForDateProvider(dateKey));

    return logAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(
          color: AppColors.accent,
          strokeWidth: 2,
        ),
      ),
      error: (_, __) => Center(
        child: Text(
          'Failed to load log.',
          style: AppTextStyles.bodyMedium
              .copyWith(color: AppColors.textSecondary),
        ),
      ),
      data: (log) {
        if (log == null ||
            (log.tasks.isEmpty && log.routines.isEmpty)) {
          return _EmptyState();
        }
        return _LogContent(
          tasks: log.tasks,
          routines: log.routines,
          score: log.score,
        );
      },
    );
  }
}

// ── Shared content widget ─────────────────────────────────────────────────────

class _LogContent extends StatelessWidget {
  final List<DailyLogTask> tasks;
  final List<DailyLogRoutine> routines;
  final int score;

  const _LogContent({
    required this.tasks,
    required this.routines,
    required this.score,
  });

  String _formatMins(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding:
          const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      children: [
        // Score chip
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star_rounded,
                      size: 14, color: AppColors.accent),
                  const SizedBox(width: 6),
                  Text(
                    '$score / 100',
                    style: AppTextStyles.labelMedium
                        .copyWith(color: AppColors.textPrimary),
                  ),
                ],
              ),
            ),
          ],
        ),

        if (tasks.isNotEmpty) ...[
          const SizedBox(height: 24),
          const _SectionHeader(label: 'TASKS'),
          const SizedBox(height: 10),
          ...tasks.map((t) => _TaskRow(task: t)),
        ],

        if (routines.isNotEmpty) ...[
          const SizedBox(height: 24),
          const _SectionHeader(label: 'ROUTINES'),
          const SizedBox(height: 10),
          ...routines.map((r) => _RoutineRow(
                routine: r,
                formatMins: _formatMins,
              )),
        ],

        const SizedBox(height: 24),
      ],
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'No activity for this day.',
        style: AppTextStyles.bodyMedium
            .copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}

// ── Section header ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String label;

  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: AppTextStyles.labelSmall.copyWith(
        color: AppColors.textMuted,
        letterSpacing: 1.2,
      ),
    );
  }
}

// ── Task row ──────────────────────────────────────────────────────────────────

class _TaskRow extends StatelessWidget {
  final DailyLogTask task;

  const _TaskRow({required this.task});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(task.title, style: AppTextStyles.bodyMedium),
          ),
          const SizedBox(width: 12),
          _StatusChip(
            label: task.completed ? 'Completed' : 'Not completed',
            color: task.completed
                ? AppColors.success
                : AppColors.textMuted,
          ),
        ],
      ),
    );
  }
}

// ── Routine row ───────────────────────────────────────────────────────────────

class _RoutineRow extends StatelessWidget {
  final DailyLogRoutine routine;
  final String Function(int) formatMins;

  const _RoutineRow({
    required this.routine,
    required this.formatMins,
  });

  @override
  Widget build(BuildContext context) {
    final logged = routine.sessions.isNotEmpty;
    final totalMins = routine.totalLoggedMinutes;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(routine.name,
                    style: AppTextStyles.bodyMedium),
              ),
              const SizedBox(width: 12),
              _StatusChip(
                label: logged
                    ? formatMins(totalMins)
                    : 'Not logged',
                color: logged
                    ? AppColors.success
                    : AppColors.textMuted,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Planned: ${formatMins(routine.plannedMinutes)}',
            style: AppTextStyles.bodySmall,
          ),
          // Show session time details
          if (routine.sessions.length > 1) ...[
            const SizedBox(height: 4),
            ...routine.sessions.map((s) {
              final hasTime =
                  s.actualStart != null && s.actualEnd != null;
              return Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  hasTime
                      ? '${s.actualStart!.format()} – ${s.actualEnd!.format()}  ·  ${formatMins(s.minutesLogged)}'
                      : formatMins(s.minutesLogged),
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary),
                ),
              );
            }),
          ] else if (routine.sessions.length == 1 &&
              routine.sessions.first.actualStart != null &&
              routine.sessions.first.actualEnd != null) ...[
            const SizedBox(height: 2),
            Text(
              '${routine.sessions.first.actualStart!.format()} – ${routine.sessions.first.actualEnd!.format()}',
              style: AppTextStyles.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

// ── Status chip ───────────────────────────────────────────────────────────────

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
