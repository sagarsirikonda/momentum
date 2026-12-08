import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/recovery_task_model.dart';
import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';

class RecoveryRequiredScreen extends ConsumerWidget {
  const RecoveryRequiredScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final carriedTasks = ref.watch(carriedOverTasksProvider);
    final recoveryTasks = ref.watch(activeRecoveryTasksProvider);

    // All resolved — shouldn't normally land here, but handle gracefully
    if (carriedTasks.isEmpty && recoveryTasks.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle_outline_rounded,
                      size: 48, color: AppColors.success),
                  const SizedBox(height: 16),
                  Text('All caught up', style: AppTextStyles.headingSmall),
                  const SizedBox(height: 8),
                  Text(
                    'Nothing needs your attention right now.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 32),
                  AppButton(
                    label: 'Go home',
                    onPressed: () => context.go('/home'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Sort carried tasks: most urgent (highest carriedDays) first
    final sortedCarried = [...carriedTasks]
      ..sort((a, b) => (b.carriedDays ?? 1).compareTo(a.carriedDays ?? 1));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                onPressed: () => context.go('/home'),
                icon: const Icon(Icons.arrow_back_rounded,
                    color: AppColors.textSecondary),
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
              ),
              const SizedBox(height: 8),
              Text(
                'Some things need your attention.',
                style: AppTextStyles.headingMedium,
              ).animate().fadeIn(duration: 200.ms),
              const SizedBox(height: 10),
              Text(
                'Completing these helps restore your momentum.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ).animate().fadeIn(duration: 200.ms, delay: 40.ms),
              const SizedBox(height: 32),

              Expanded(
                child: ListView(
                  children: [
                    // ── Still active (carried-over tasks) ──────────────────
                    if (sortedCarried.isNotEmpty) ...[
                      Text('Pending tasks',
                              style: AppTextStyles.labelLarge.copyWith(
                                  color: AppColors.textSecondary))
                          .animate()
                          .fadeIn(duration: 200.ms, delay: 60.ms),
                      const SizedBox(height: 10),
                      ...sortedCarried.asMap().entries.map((e) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _CarriedTaskItem(task: e.value)
                              .animate()
                              .fadeIn(
                                duration: 200.ms,
                                delay: (80 + e.key * 30).ms,
                              )
                              .slideY(begin: 0.04, end: 0),
                        );
                      }),
                    ],

                    // ── Recovery tasks (system-generated) ──────────────────
                    if (recoveryTasks.isNotEmpty) ...[
                      if (sortedCarried.isNotEmpty)
                        const SizedBox(height: 24),
                      Text('Recovery tasks',
                              style: AppTextStyles.labelLarge.copyWith(
                                  color: AppColors.textSecondary))
                          .animate()
                          .fadeIn(duration: 200.ms, delay: 80.ms),
                      const SizedBox(height: 4),
                      Text(
                        'Complete these to restore your momentum.',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textMuted),
                      ).animate().fadeIn(duration: 200.ms, delay: 90.ms),
                      const SizedBox(height: 10),
                      ...recoveryTasks.asMap().entries.map((e) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _RecoveryItem(task: e.value)
                              .animate()
                              .fadeIn(
                                duration: 200.ms,
                                delay: (100 + e.key * 30).ms,
                              )
                              .slideY(begin: 0.04, end: 0),
                        );
                      }),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 20),
              AppButton(
                label: 'Go to Home',
                fullWidth: true,
                onPressed: () => context.go('/home'),
              ).animate().fadeIn(duration: 200.ms, delay: 100.ms),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Carried-over task row ─────────────────────────────────────────────────────

class _CarriedTaskItem extends StatelessWidget {
  final TaskModel task;

  const _CarriedTaskItem({required this.task});

  @override
  Widget build(BuildContext context) {
    final days = task.carriedDays ?? 1;
    final remaining = (3 - days).clamp(0, 3);
    final isUrgent = remaining <= 1;

    return GestureDetector(
      onTap: () => context.push('/recovery/${task.id}'),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isUrgent
                ? AppColors.warning.withValues(alpha: 0.6)
                : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.only(right: 12, top: 2),
              decoration: BoxDecoration(
                color: isUrgent ? AppColors.warning : AppColors.accent,
                shape: BoxShape.circle,
              ),
            ),
            Expanded(
              child: Text(task.title, style: AppTextStyles.bodyMedium),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: isUrgent
                    ? AppColors.warning.withValues(alpha: 0.12)
                    : AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                remaining == 0
                    ? 'Overdue'
                    : '$remaining day${remaining == 1 ? '' : 's'} left',
                style: AppTextStyles.caption.copyWith(
                  color: isUrgent ? AppColors.warning : AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded,
                size: 18, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

// ── Recovery task row (completable inline) ────────────────────────────────────

class _RecoveryItem extends ConsumerWidget {
  final RecoveryTask task;

  const _RecoveryItem({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () =>
                ref.read(recoveryTasksProvider.notifier).completeTask(task.id),
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(color: AppColors.border, width: 1.5),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(task.title, style: AppTextStyles.bodyMedium),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              '+${task.points}',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
