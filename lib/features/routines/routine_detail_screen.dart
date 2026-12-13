import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/routine_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/momentum_day.dart';
import '../../shared/widgets/app_button.dart';

class RoutineDetailScreen extends ConsumerWidget {
  final String routineId;

  const RoutineDetailScreen({super.key, required this.routineId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider);
    final routine = routines.where((r) => r.id == routineId).firstOrNull;

    if (routine == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded,
                color: AppColors.textPrimary),
            onPressed: () => Navigator.of(context).pop(),
          ),
          elevation: 0,
        ),
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Routine not found',
                    style: AppTextStyles.headingMedium),
                const SizedBox(height: 20),
                AppButton.ghost(
                  label: 'Go back',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final today = momentumToday();
    bool onDay(RoutineLog l, DateTime d) {
      final ld = momentumDayOf(l.date);
      return ld.year == d.year && ld.month == d.month && ld.day == d.day;
    }

    final todayLog =
        routine.recentLogs.where((l) => onDay(l, today)).firstOrNull;

    // Last 5 days (yesterday and before)
    final last5 = List.generate(5, (i) {
      final d = DateTime(today.year, today.month, today.day - (i + 1));
      final log = routine.recentLogs.where((l) => onDay(l, d)).firstOrNull;
      return (date: d, log: log);
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded,
              color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Routine name
              Text(
                routine.name,
                style: AppTextStyles.headingLarge,
              ).animate().fadeIn(duration: 200.ms),

              const SizedBox(height: 10),

              // Duration + planned time chips
              Row(
                children: [
                  _InfoChip(label: routine.durationLabel),
                  if (routine.plannedTimeLabel != null) ...[
                    const SizedBox(width: 8),
                    _InfoChip(label: routine.plannedTimeLabel!),
                  ],
                ],
              ).animate().fadeIn(duration: 200.ms, delay: 40.ms),

              const SizedBox(height: 28),

              // Today section
              const _SectionLabel(label: 'Today')
                  .animate()
                  .fadeIn(duration: 200.ms, delay: 60.ms),

              const SizedBox(height: 10),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: todayLog != null
                    ? Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 16,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Logged: ${_formatMinutes(todayLog.minutesLogged)}',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        'Not logged today',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
              ).animate().fadeIn(duration: 200.ms, delay: 80.ms),

              const SizedBox(height: 28),

              // Recent history section
              const _SectionLabel(label: 'Recent history')
                  .animate()
                  .fadeIn(duration: 200.ms, delay: 100.ms),

              const SizedBox(height: 10),

              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: List.generate(last5.length, (i) {
                    final entry = last5[i];
                    final isLast = i == last5.length - 1;
                    return _HistoryRow(
                      date: entry.date,
                      log: entry.log,
                      showDivider: !isLast,
                    )
                        .animate()
                        .fadeIn(
                          duration: 200.ms,
                          delay: (100 + i * 25).ms,
                        );
                  }),
                ),
              ).animate().fadeIn(duration: 200.ms, delay: 100.ms),

              const SizedBox(height: 32),

              // Edit button
              AppButton.secondary(
                label: 'Edit routine',
                fullWidth: true,
                onPressed: () =>
                    context.push('/routines/$routineId/edit'),
              ).animate().fadeIn(duration: 200.ms, delay: 160.ms),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  String _formatMinutes(int minutes) {
    if (minutes >= 60) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      return m > 0 ? '${h}h ${m}m' : '${h}h';
    }
    return '${minutes}m';
  }
}

// ── History Row ──────────────────────────────────────────────────────────────

class _HistoryRow extends StatelessWidget {
  final DateTime date;
  final RoutineLog? log;
  final bool showDivider;

  const _HistoryRow({
    required this.date,
    required this.log,
    required this.showDivider,
  });

  String _formatMinutes(int minutes) {
    if (minutes >= 60) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      return m > 0 ? '${h}h ${m}m' : '${h}h';
    }
    return '${minutes}m';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                DateFormat('EEE, d MMM').format(date),
                style: AppTextStyles.bodyMedium,
              ),
              log != null
                  ? Text(
                      _formatMinutes(log!.minutesLogged),
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.success,
                      ),
                    )
                  : Text(
                      'Not logged',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1, color: AppColors.border),
      ],
    );
  }
}

// ── Info Chip ────────────────────────────────────────────────────────────────

class _InfoChip extends StatelessWidget {
  final String label;

  const _InfoChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        style: AppTextStyles.labelSmall,
      ),
    );
  }
}

// ── Section Label ────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String label;

  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: AppTextStyles.headingSmall,
    );
  }
}
