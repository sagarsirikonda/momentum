import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/scaffold_with_nav.dart';
import 'year_heatmap.dart';

class RecordHistoryScreen extends ConsumerWidget {
  const RecordHistoryScreen({super.key});

  static const List<_RangeItem> _ranges = [
    _RangeItem(label: 'This week', range: 'this_week', requiresPro: false),
    _RangeItem(label: 'Last week', range: 'last_week', requiresPro: true),
    _RangeItem(label: 'This month', range: 'this_month', requiresPro: false),
    _RangeItem(label: 'Last month', range: 'last_month', requiresPro: true),
    _RangeItem(label: 'Custom range', range: 'custom', requiresPro: true),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(activeTabProvider.notifier).state = 3;
    });

    final isPro = ref.watch(userSettingsProvider).isPro;

    return ScaffoldWithNav(
      showNav: false,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 28),
              Text('Record', style: AppTextStyles.headingLarge),
              const SizedBox(height: 24),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Insights ──────────────────────────────────────
                      _InsightsListItem(
                        isPro: isPro,
                        onTap: isPro
                            ? () => context.push('/insights')
                            : () => _showProPrompt(context),
                      ),
                      const Divider(
                          color: AppColors.border, height: 1, thickness: 1),
                      const SizedBox(height: 16),
                      Text(
                        'Period summary',
                        style: AppTextStyles.labelMedium
                            .copyWith(color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 4),
                      // ── Period ranges ─────────────────────────────────
                      ..._ranges.asMap().entries.map((entry) {
                        final item = entry.value;
                        final isLast = entry.key == _ranges.length - 1;
                        final locked = item.requiresPro && !isPro;
                        return _RangeListItem(
                          item: item,
                          locked: locked,
                          showDivider: !isLast,
                          onTap: locked
                              ? () => _showProPrompt(context)
                              : item.range == 'custom'
                                  ? () => _pickCustomRange(context)
                                  : () => context.push(
                                        '/record/summary?range=${item.range}',
                                      ),
                        );
                      }),
                      const SizedBox(height: 16),
                      const Divider(
                          color: AppColors.border, height: 1, thickness: 1),
                      const SizedBox(height: 16),
                      // ── Year heatmap ──────────────────────────────────
                      const YearHeatmap(),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Asks for a start/end date, then opens the summary for that range.
  Future<void> _pickCustomRange(BuildContext context) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: today.subtract(const Duration(days: 6)),
        end: today,
      ),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppColors.accent,
            surface: AppColors.surface,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !context.mounted) return;
    final fmt = DateFormat('yyyy-MM-dd');
    context.push('/record/summary?range=custom'
        '&start=${fmt.format(picked.start)}&end=${fmt.format(picked.end)}');
  }

  void _showProPrompt(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pro feature', style: AppTextStyles.headingSmall),
            const SizedBox(height: 8),
            Text(
              'Extended history is available to Pro users. Upgrade once to unlock all time ranges.',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            AppButton(
              label: 'View Pro',
              fullWidth: true,
              onPressed: () {
                Navigator.of(ctx).pop();
                context.push('/settings/subscription');
              },
            ),
            const SizedBox(height: 8),
            AppButton.ghost(
              label: 'Not now',
              fullWidth: true,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Insights list item ────────────────────────────────────────────────────────

class _InsightsListItem extends StatelessWidget {
  final bool isPro;
  final VoidCallback onTap;

  const _InsightsListItem({required this.isPro, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Insights',
                style: AppTextStyles.bodyLarge.copyWith(
                  color: isPro ? AppColors.textPrimary : AppColors.textMuted,
                ),
              ),
            ),
            if (!isPro)
              const Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: AppColors.textMuted,
              )
            else ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                      color: AppColors.accent.withValues(alpha: 0.3)),
                ),
                child: Text(
                  'PRO',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.accent,
                    fontSize: 9,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Data ──────────────────────────────────────────────────────────────────────

class _RangeItem {
  final String label;
  final String range;
  final bool requiresPro;
  const _RangeItem({
    required this.label,
    required this.range,
    required this.requiresPro,
  });
}

// ── List item ─────────────────────────────────────────────────────────────────

class _RangeListItem extends StatelessWidget {
  final _RangeItem item;
  final bool locked;
  final bool showDivider;
  final VoidCallback onTap;

  const _RangeListItem({
    required this.item,
    required this.locked,
    required this.showDivider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.label,
                    style: AppTextStyles.bodyLarge.copyWith(
                      color:
                          locked ? AppColors.textMuted : AppColors.textPrimary,
                    ),
                  ),
                ),
                if (locked)
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: AppColors.textMuted,
                  )
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
              ],
            ),
          ),
        ),
        if (showDivider)
          const Divider(color: AppColors.border, height: 1, thickness: 1),
      ],
    );
  }
}
