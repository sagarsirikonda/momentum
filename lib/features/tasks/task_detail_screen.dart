import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';

class TaskDetailScreen extends ConsumerWidget {
  final String taskId;

  const TaskDetailScreen({super.key, required this.taskId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksProvider);
    final task = tasks.where((t) => t.id == taskId).firstOrNull;

    if (task == null) {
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
                Text('Task not found', style: AppTextStyles.headingMedium),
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

    final isCompleted = task.status == TaskStatus.completed;
    final isCarried = task.status == TaskStatus.carriedOver;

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
              // Title
              Text(
                task.title,
                style: AppTextStyles.headingLarge,
              ).animate().fadeIn(duration: 200.ms),

              const SizedBox(height: 14),

              // Status chip
              _StatusChip(task: task)
                  .animate()
                  .fadeIn(duration: 200.ms, delay: 40.ms),

              if (task.notes != null && task.notes!.isNotEmpty) ...[
                const SizedBox(height: 24),
                _Section(
                  label: 'Notes',
                  child: Text(
                    task.notes!,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.6,
                    ),
                  ),
                ).animate().fadeIn(duration: 200.ms, delay: 60.ms),
              ],

              const SizedBox(height: 24),

              // Effort label
              _Section(
                label: 'Effort',
                child: _EffortBadge(effort: task.effort),
              ).animate().fadeIn(duration: 200.ms, delay: 80.ms),

              if (isCarried) ...[
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded,
                          size: 16, color: AppColors.textSecondary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'This task was carried over from a previous day.',
                          style: AppTextStyles.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ).animate().fadeIn(duration: 200.ms, delay: 100.ms),
              ],

              const SizedBox(height: 36),

              // Edit button
              AppButton.secondary(
                label: 'Edit task',
                fullWidth: true,
                onPressed: () => context.push('/tasks/$taskId/edit'),
              ).animate().fadeIn(duration: 200.ms, delay: 120.ms),

              const SizedBox(height: 12),

              // Toggle complete
              if (isCompleted)
                AppButton.ghost(
                  label: 'Mark as pending',
                  fullWidth: true,
                  onPressed: () {
                    ref
                        .read(tasksProvider.notifier)
                        .toggleComplete(task.id);
                    Navigator.of(context).pop();
                  },
                ).animate().fadeIn(duration: 200.ms, delay: 140.ms)
              else
                AppButton(
                  label: 'Mark as done',
                  fullWidth: true,
                  onPressed: () {
                    ref
                        .read(tasksProvider.notifier)
                        .toggleComplete(task.id);
                    Navigator.of(context).pop();
                  },
                ).animate().fadeIn(duration: 200.ms, delay: 140.ms),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Status Chip ──────────────────────────────────────────────────────────────

class _StatusChip extends StatelessWidget {
  final TaskModel task;

  const _StatusChip({required this.task});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (task.status) {
      TaskStatus.completed => ('Completed', AppColors.success),
      TaskStatus.carriedOver => ('Carried over', AppColors.warning),
      TaskStatus.recovered => ('Recovered', AppColors.accent),
      _ => ('Pending', AppColors.textSecondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: AppTextStyles.labelSmall.copyWith(color: color),
      ),
    );
  }
}

// ── Effort Badge ─────────────────────────────────────────────────────────────

class _EffortBadge extends StatelessWidget {
  final TaskEffort effort;

  const _EffortBadge({required this.effort});

  @override
  Widget build(BuildContext context) {
    final label = switch (effort) {
      TaskEffort.low => 'Low',
      TaskEffort.medium => 'Medium',
      TaskEffort.high => 'High',
    };

    return Text(
      label,
      style: AppTextStyles.bodyMedium.copyWith(
        color: AppColors.textPrimary,
      ),
    );
  }
}

// ── Section ───────────────────────────────────────────────────────────────────

class _Section extends StatelessWidget {
  final String label;
  final Widget child;

  const _Section({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.labelMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}
