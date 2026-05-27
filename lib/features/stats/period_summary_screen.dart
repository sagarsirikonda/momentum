import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/daily_log_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';

String _periodLabel(String range) {
  switch (range) {
    case 'last_week':
      return 'Last week';
    case 'this_month':
      return 'This month';
    case 'last_month':
      return 'Last month';
    default:
      return 'This week';
  }
}

/// Returns the [start, end] date strings ("YYYY-MM-DD") for a named range.
({String start, String end}) _dateRange(String range) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final fmt = DateFormat('yyyy-MM-dd');

  switch (range) {
    case 'last_week':
      final endOfLastWeek =
          today.subtract(Duration(days: today.weekday));
      final startOfLastWeek =
          endOfLastWeek.subtract(const Duration(days: 6));
      return (start: fmt.format(startOfLastWeek), end: fmt.format(endOfLastWeek));

    case 'this_month':
      final start = DateTime(today.year, today.month, 1);
      return (start: fmt.format(start), end: fmt.format(today));

    case 'last_month':
      final firstOfThisMonth = DateTime(today.year, today.month, 1);
      final lastOfLastMonth =
          firstOfThisMonth.subtract(const Duration(days: 1));
      final firstOfLastMonth =
          DateTime(lastOfLastMonth.year, lastOfLastMonth.month, 1);
      return (
        start: fmt.format(firstOfLastMonth),
        end: fmt.format(lastOfLastMonth)
      );

    default: // this_week
      final startOfWeek =
          today.subtract(Duration(days: today.weekday - 1));
      return (start: fmt.format(startOfWeek), end: fmt.format(today));
  }
}

// ── Screen ────────────────────────────────────────────────────────────────────

class PeriodSummaryScreen extends ConsumerWidget {
  final String range;

  const PeriodSummaryScreen({super.key, required this.range});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = _periodLabel(range);
    final dates = _dateRange(range);
    final logsAsync =
        ref.watch(logsForRangeProvider((start: dates.start, end: dates.end)));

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
              'Summary',
              style: AppTextStyles.labelLarge
                  .copyWith(color: AppColors.textSecondary),
            ),
            Text(
              label,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: logsAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(
              color: AppColors.accent,
              strokeWidth: 2,
            ),
          ),
          error: (_, __) => Center(
            child: Text(
              'Failed to load data.',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary),
            ),
          ),
          data: (logs) => _SummaryBody(
            logs: logs,
            range: range,
          ),
        ),
      ),
    );
  }
}

// ── Summary body ──────────────────────────────────────────────────────────────

class _SummaryBody extends StatelessWidget {
  final List<DailyLog> logs;
  final String range;

  const _SummaryBody({required this.logs, required this.range});

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return ListView(
        padding:
            const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        children: [
          AppCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  const Icon(Icons.bar_chart_rounded,
                      size: 40, color: AppColors.textMuted),
                  const SizedBox(height: 16),
                  Text(
                    'No activity data yet',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Complete tasks and log routines to\nbuild your activity history.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),
          _ActionButtons(),
        ],
      );
    }

    // Compute aggregates
    final activeDays = logs.length;
    final avgScore = logs.isEmpty
        ? 0
        : (logs.fold(0, (sum, l) => sum + l.score) / logs.length)
            .round();
    final totalTasksCompleted =
        logs.fold(0, (sum, l) => sum + l.tasksCompleted);
    final totalTasksAssigned =
        logs.fold(0, (sum, l) => sum + l.tasks.length);
    final totalRoutinesLogged =
        logs.fold(0, (sum, l) => sum + l.routinesLogged);
    final streakDays = logs.where((l) => l.streakDay).length;

    return ListView(
      padding:
          const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      children: [
        // Active days
        _StatCard(
          label: 'Active days',
          value: '$activeDays',
          sub: _rangeDaysLabel(range),
        ),
        const SizedBox(height: 12),

        // Average score
        _StatCard(
          label: 'Average score',
          value: '$avgScore / 100',
          sub: 'daily score for this period',
        ),
        const SizedBox(height: 12),

        // Tasks
        _StatCard(
          label: 'Tasks completed',
          value: '$totalTasksCompleted',
          sub: totalTasksAssigned > 0
              ? 'out of $totalTasksAssigned assigned'
              : 'no tasks assigned',
        ),
        const SizedBox(height: 12),

        // Routines
        _StatCard(
          label: 'Routine sessions',
          value: '$totalRoutinesLogged',
          sub: 'total logged sessions',
        ),
        const SizedBox(height: 12),

        // Streak days
        _StatCard(
          label: 'Streak days',
          value: '$streakDays',
          sub: 'days that counted toward your streak',
        ),

        const SizedBox(height: 32),
        _ActionButtons(),
        const SizedBox(height: 24),
      ],
    );
  }

  String _rangeDaysLabel(String range) {
    switch (range) {
      case 'last_week':
        return 'days active last week';
      case 'this_month':
        return 'days active this month';
      case 'last_month':
        return 'days active last month';
      default:
        return 'days active this week';
    }
  }
}

// ── Stat card ─────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;

  const _StatCard({
    required this.label,
    required this.value,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: AppTextStyles.labelMedium
                        .copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                Text(sub,
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Text(
            value,
            style: AppTextStyles.headingSmall
                .copyWith(color: AppColors.accent),
          ),
        ],
      ),
    );
  }
}

// ── Action buttons ────────────────────────────────────────────────────────────

class _ActionButtons extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AppButton.ghost(
            label: 'Back to record',
            fullWidth: true,
            onPressed: () => context.pop(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AppButton.secondary(
            label: 'View calendar',
            fullWidth: true,
            onPressed: () => context.go('/calendar'),
          ),
        ),
      ],
    );
  }
}
