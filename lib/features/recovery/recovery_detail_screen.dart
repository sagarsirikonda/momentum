import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/task_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/providers/app_providers.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';

class RecoveryDetailScreen extends ConsumerWidget {
  final String taskId;

  const RecoveryDetailScreen({super.key, required this.taskId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksProvider);
    final task = tasks.where((t) => t.id == taskId).firstOrNull;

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
        title: Text(
          'Recovery',
          style: AppTextStyles.labelLarge
              .copyWith(color: AppColors.textSecondary),
        ),
      ),
      body: task == null
          ? Center(
              child: Text(
                'Task not found.',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary),
              ),
            )
          : _DetailBody(task: task),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  final TaskModel task;

  const _DetailBody({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = task.carriedDays ?? 1;
    final remaining = (3 - days).clamp(0, 3);
    final isOverdue = remaining == 0;
    final carriedSince = task.createdAt;
    final formattedDate =
        DateFormat('MMM d, yyyy').format(carriedSince);

    return SafeArea(
      child: SingleChildScrollView(
        padding:
            const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(task.title, style: AppTextStyles.headingMedium),
            const SizedBox(height: 28),

            AppCard(
              child: Column(
                children: [
                  _InfoRow(
                    label: 'Created',
                    value: formattedDate,
                  ),
                  const SizedBox(height: 16),
                  const Divider(
                      color: AppColors.border, height: 1, thickness: 1),
                  const SizedBox(height: 16),
                  _InfoRow(
                    label: 'Pending for',
                    value:
                        '$days day${days == 1 ? '' : 's'}',
                  ),
                  const SizedBox(height: 16),
                  const Divider(
                      color: AppColors.border, height: 1, thickness: 1),
                  const SizedBox(height: 16),
                  isOverdue
                      ? const _InfoRowColored(
                          label: 'Deadline',
                          text: 'Overdue — resolve now',
                          color: AppColors.warning,
                        )
                      : _InfoRowAccent(
                          label: 'Complete within',
                          accentText: '$remaining',
                          trailingText:
                              ' day${remaining == 1 ? '' : 's'} remaining',
                          accentColor: remaining == 1
                              ? AppColors.warning
                              : AppColors.accent,
                        ),
                ],
              ),
            ),

            if (task.notes != null && task.notes!.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                'Notes',
                style: AppTextStyles.labelMedium
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              AppCard(
                child: Text(
                  task.notes!,
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],

            const SizedBox(height: 40),
            AppButton(
              label: 'Add to today',
              fullWidth: true,
              onPressed: () async {
                if (hasDuplicateTodayTask(
                    ref.read(todayTasksProvider), task.title,
                    excludeId: task.id)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.surface,
                      content: Text('"${task.title}" already exists for today',
                          style: AppTextStyles.bodyMedium),
                    ),
                  );
                  return;
                }
                await ref
                    .read(tasksProvider.notifier)
                    .bringToToday(task.id);
                if (context.mounted) context.go('/home');
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

// ── Info row widgets ──────────────────────────────────────────────────────────

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _InfoRowAccent extends StatelessWidget {
  final String label;
  final String accentText;
  final String trailingText;
  final Color accentColor;

  const _InfoRowAccent({
    required this.label,
    required this.accentText,
    required this.trailingText,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.textSecondary),
          ),
        ),
        Expanded(
          child: RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: accentText,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextSpan(
                  text: trailingText,
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoRowColored extends StatelessWidget {
  final String label;
  final String text;
  final Color color;

  const _InfoRowColored({
    required this.label,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.bodyMedium.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
