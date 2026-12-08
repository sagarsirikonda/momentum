import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';

class TaskCarryOverScreen extends ConsumerWidget {
  const TaskCarryOverScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final carriedTasks = ref.watch(carriedOverTasksProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),

              // Title
              Text(
                'Carried forward',
                style: AppTextStyles.headingMedium,
              ).animate().fadeIn(duration: 200.ms),

              const SizedBox(height: 8),

              // Subtitle
              Text(
                'These tasks were not completed and have carried into today.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ).animate().fadeIn(duration: 200.ms, delay: 40.ms),

              const SizedBox(height: 28),

              // Task list or empty state
              if (carriedTasks.isEmpty)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 48,
                          color: AppColors.success,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No carried tasks',
                          style: AppTextStyles.headingSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'You completed everything — great work.',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 32),
                        AppButton(
                          label: 'Go home',
                          onPressed: () => context.go('/home'),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 220.ms, delay: 60.ms),
                )
              else ...[
                Expanded(
                  child: ListView.separated(
                    itemCount: carriedTasks.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final task = carriedTasks[index];
                      return _CarriedTaskTile(task: task)
                          .animate()
                          .fadeIn(
                            duration: 200.ms,
                            delay: (60 + index * 30).ms,
                          )
                          .slideY(begin: 0.04, end: 0);
                    },
                  ),
                ),

                const SizedBox(height: 20),

                // Continue button
                AppButton(
                  label: 'Continue',
                  fullWidth: true,
                  onPressed: () => context.go('/home'),
                ).animate().fadeIn(duration: 200.ms, delay: 120.ms),

                const SizedBox(height: 10),

                // Review tasks ghost button
                AppButton.ghost(
                  label: 'Review tasks',
                  fullWidth: true,
                  onPressed: () => context.go('/home'),
                ).animate().fadeIn(duration: 200.ms, delay: 140.ms),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Carried Task Tile ────────────────────────────────────────────────────────

class _CarriedTaskTile extends StatelessWidget {
  final TaskModel task;

  const _CarriedTaskTile({required this.task});

  @override
  Widget build(BuildContext context) {
    final effortLabel = switch (task.effort) {
      TaskEffort.low => 'Low',
      TaskEffort.medium => 'Medium',
      TaskEffort.high => 'High',
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              task.title,
              style: AppTextStyles.bodyMedium,
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              effortLabel,
              style: AppTextStyles.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}
