import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';

class StreakPausedScreen extends ConsumerWidget {
  const StreakPausedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(streakProvider);
    final daysRemaining = streak.daysRemaining ?? 2;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Streak paused', style: AppTextStyles.headingMedium),
              const SizedBox(height: 12),
              Text(
                'Your streak is currently paused.',
                style: AppTextStyles.bodyLarge,
              ),
              const SizedBox(height: 24),

              // Pending items card
              const AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _PendingRow(
                      label: 'Recovery tasks pending',
                      value: '2',
                    ),
                    SizedBox(height: 10),
                    _PendingRow(
                      label: 'Carried-forward tasks',
                      value: '1',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Time remaining row
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Text(
                      'Time remaining',
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.textSecondary),
                    ),
                    const Spacer(),
                    Text(
                      '$daysRemaining',
                      style: AppTextStyles.headingSmall
                          .copyWith(color: AppColors.accent),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'day${daysRemaining == 1 ? '' : 's'}',
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // To resume instruction
              Text(
                'Complete the pending items before time runs out.',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary),
              ),
              const Spacer(),

              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Go to today',
                      onPressed: () => context.go('/home'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton.secondary(
                      label: 'View record',
                      onPressed: () => context.go('/record'),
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

class _PendingRow extends StatelessWidget {
  final String label;
  final String value;

  const _PendingRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary),
          ),
        ),
        Text(
          value,
          style: AppTextStyles.labelLarge,
        ),
      ],
    );
  }
}
