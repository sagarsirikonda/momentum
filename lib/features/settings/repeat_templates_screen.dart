import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/repeat_template_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

class RepeatTemplatesScreen extends ConsumerWidget {
  const RepeatTemplatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templates = ref.watch(repeatTemplatesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded,
              color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('Repeat templates', style: AppTextStyles.headingSmall),
        elevation: 0,
      ),
      body: templates.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Text(
                  'No repeat templates yet.\nEnable "Repeat this task" when creating a task.',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.separated(
              padding: EdgeInsets.zero,
              itemCount: templates.length,
              separatorBuilder: (_, __) =>
                  const Divider(color: AppColors.border, height: 1),
              itemBuilder: (_, i) {
                final t = templates[i];
                return _TemplateRow(template: t);
              },
            ),
    );
  }
}

class _TemplateRow extends ConsumerWidget {
  final RepeatTemplate template;
  const _TemplateRow({required this.template});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(template.title, style: AppTextStyles.bodyLarge),
                    if (template.isPaused) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text('Paused',
                            style: AppTextStyles.caption
                                .copyWith(color: AppColors.textMuted)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  template.scheduleLabel,
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textSecondary),
                ),
                if (template.consecutiveSkips > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Skipped ${template.consecutiveSkips}× in a row',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textMuted),
                  ),
                ],
              ],
            ),
          ),
          // Pause / resume toggle
          IconButton(
            icon: Icon(
              template.isPaused
                  ? Icons.play_circle_outline_rounded
                  : Icons.pause_circle_outline_rounded,
              color: AppColors.textSecondary,
              size: 22,
            ),
            tooltip: template.isPaused ? 'Resume' : 'Pause',
            onPressed: () async {
              final updated =
                  template.copyWith(isPaused: !template.isPaused);
              await ref
                  .read(repeatTemplatesProvider.notifier)
                  .updateTemplate(updated);
            },
          ),
          // Delete
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded,
                color: AppColors.error, size: 20),
            tooltip: 'Delete',
            onPressed: () => _confirmDelete(context, ref),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: AppColors.border),
        ),
        title: Text('Delete template?', style: AppTextStyles.headingSmall),
        content: Text(
          'Future suggestions for "${template.title}" will stop. Past task instances are unaffected.',
          style: AppTextStyles.bodyMedium
              .copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(context, rootNavigator: true).pop(),
            child: Text('Cancel',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context, rootNavigator: true).pop();
              await ref
                  .read(repeatTemplatesProvider.notifier)
                  .deleteTemplate(template.id);
            },
            child: Text('Delete',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}
