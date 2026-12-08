import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_text_field.dart';

enum _FeedbackOption { notUseful, okay, helpful }

class RecoveryFeedbackScreen extends ConsumerStatefulWidget {
  final String taskId;

  const RecoveryFeedbackScreen({super.key, required this.taskId});

  @override
  ConsumerState<RecoveryFeedbackScreen> createState() =>
      _RecoveryFeedbackScreenState();
}

class _RecoveryFeedbackScreenState
    extends ConsumerState<RecoveryFeedbackScreen> {
  _FeedbackOption? _selected;
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
          'Feedback',
          style: AppTextStyles.labelLarge.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How was this for you?',
                style: AppTextStyles.headingSmall,
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  _FeedbackChip(
                    label: 'Not useful',
                    selected: _selected == _FeedbackOption.notUseful,
                    onTap: () =>
                        setState(() => _selected = _FeedbackOption.notUseful),
                  ),
                  const SizedBox(width: 10),
                  _FeedbackChip(
                    label: 'Okay',
                    selected: _selected == _FeedbackOption.okay,
                    onTap: () =>
                        setState(() => _selected = _FeedbackOption.okay),
                  ),
                  const SizedBox(width: 10),
                  _FeedbackChip(
                    label: 'Helpful',
                    selected: _selected == _FeedbackOption.helpful,
                    onTap: () =>
                        setState(() => _selected = _FeedbackOption.helpful),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              AppTextField(
                label: 'Note (optional)',
                hint: 'Add a note',
                controller: _noteController,
                maxLines: 3,
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: AppButton.ghost(
                      label: 'Skip',
                      fullWidth: true,
                      onPressed: () {
                        ref
                            .read(tasksProvider.notifier)
                            .completeRecovery(widget.taskId);
                        context.go('/home');
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      label: 'Done',
                      fullWidth: true,
                      onPressed: () {
                        ref
                            .read(tasksProvider.notifier)
                            .completeRecovery(widget.taskId);
                        context.go('/home');
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedbackChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FeedbackChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.accent : AppColors.border,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: AppTextStyles.labelMedium.copyWith(
                color: selected ? AppColors.background : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
