import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/providers/app_providers.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';

class ScoresScreen extends ConsumerWidget {
  const ScoresScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final score = ref.watch(scoreProvider);

    final breakdown = [
      _BreakdownItem(
        label: 'Tasks',
        points: score.tasksPoints,
        total: score.total,
      ),
      _BreakdownItem(
        label: 'Routines',
        points: score.routinesPoints,
        total: score.total,
      ),
      _BreakdownItem(
        label: 'Consistency',
        points: score.consistencyPoints,
        total: score.total,
      ),
    ];

    final dayLabels = ['Today', 'Yesterday', '2 days ago'];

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
          'Score',
          style: AppTextStyles.labelLarge.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${score.today}',
                      style: AppTextStyles.numericLarge,
                    ),
                    Text(
                      ' / ${score.total}',
                      style: AppTextStyles.bodyLarge.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              Text(
                'Breakdown',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  children: breakdown
                      .asMap()
                      .entries
                      .map((entry) => Column(
                            children: [
                              _BreakdownRow(item: entry.value),
                              if (entry.key < breakdown.length - 1) ...[
                                const SizedBox(height: 12),
                                const Divider(
                                    color: AppColors.border,
                                    height: 1,
                                    thickness: 1),
                                const SizedBox(height: 12),
                              ],
                            ],
                          ))
                      .toList(),
                ),
              ),
              const SizedBox(height: 28),
              Text(
                'Recent days',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  children: List.generate(score.recentDays.length, (i) {
                    final pts = score.recentDays[i];
                    final label = i < dayLabels.length
                        ? dayLabels[i]
                        : '${i + 1} days ago';
                    return Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              label,
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              '$pts',
                              style: AppTextStyles.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        if (i < score.recentDays.length - 1) ...[
                          const SizedBox(height: 12),
                          const Divider(
                              color: AppColors.border,
                              height: 1,
                              thickness: 1),
                          const SizedBox(height: 12),
                        ],
                      ],
                    );
                  }),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Highest: 89',
                style: AppTextStyles.bodySmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Weekly average: ${score.weeklyAverage}',
                style: AppTextStyles.bodySmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Monthly average: ${score.monthlyAverage}',
                style: AppTextStyles.bodySmall,
              ),
              const SizedBox(height: 36),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Go to today',
                      fullWidth: true,
                      onPressed: () => context.go('/home'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton.secondary(
                      label: 'View history',
                      fullWidth: true,
                      onPressed: () => context.go('/record'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _BreakdownItem {
  final String label;
  final int points;
  final int total;

  const _BreakdownItem({
    required this.label,
    required this.points,
    required this.total,
  });
}

class _BreakdownRow extends StatelessWidget {
  final _BreakdownItem item;

  const _BreakdownRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final fraction = item.total > 0 ? item.points / item.total : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(item.label, style: AppTextStyles.bodyMedium),
            Text(
              '${item.points} pts',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: fraction.clamp(0.0, 1.0),
            minHeight: 3,
            backgroundColor: AppColors.border,
            valueColor:
                const AlwaysStoppedAnimation<Color>(AppColors.accent),
          ),
        ),
      ],
    );
  }
}
