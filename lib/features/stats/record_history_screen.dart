import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_components.dart';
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
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            Text('Record', style: AppTextStyles.displayMedium),
            const SizedBox(height: 22),

            // ── Insights ──────────────────────────────────────────────
            _InsightsCard(
              isPro: isPro,
              onTap: isPro
                  ? () => context.push('/insights')
                  : () => _showProPrompt(context),
            ),
            const SizedBox(height: 28),

            // ── Period summary ────────────────────────────────────────
            const SectionHeader(title: 'Period summary'),
            const SizedBox(height: 12),
            GroupCard(
              children: [
                for (final item in _ranges)
                  _RangeRow(
                    item: item,
                    locked: item.requiresPro && !isPro,
                    onTap: item.requiresPro && !isPro
                        ? () => _showProPrompt(context)
                        : item.range == 'custom'
                            ? () => _pickCustomRange(context)
                            : () => context.push(
                                  '/record/summary?range=${item.range}',
                                ),
                  ),
              ],
            ),
            const SizedBox(height: 28),

            // ── Year heatmap ──────────────────────────────────────────
            const YearHeatmap(),
          ],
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

// ── Insights card ─────────────────────────────────────────────────────────────

class _InsightsCard extends StatelessWidget {
  final bool isPro;
  final VoidCallback onTap;

  const _InsightsCard({required this.isPro, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.violetWash,
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: const Icon(Icons.insights_rounded,
                size: 22, color: AppColors.violetText),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Insights',
                    style: AppTextStyles.bodyLarge
                        .copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('Trends, best days, top routines',
                    style: AppTextStyles.bodySmall),
              ],
            ),
          ),
          if (isPro)
            const AppTag('PRO', tone: TagTone.violet)
          else
            const Icon(Icons.lock_outline_rounded,
                size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded,
              color: AppColors.textSecondary),
        ],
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

  /// The dates this range covers, shown quietly on the right.
  String get hint {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    String span(DateTime a, DateTime b) => a.month == b.month
        ? '${a.day} – ${DateFormat('d MMM').format(b)}'
        : '${DateFormat('d MMM').format(a)} – ${DateFormat('d MMM').format(b)}';
    switch (range) {
      case 'this_week':
        return span(monday, monday.add(const Duration(days: 6)));
      case 'last_week':
        final start = monday.subtract(const Duration(days: 7));
        return span(start, start.add(const Duration(days: 6)));
      case 'this_month':
        return DateFormat('MMMM').format(today);
      case 'last_month':
        return DateFormat('MMMM').format(DateTime(today.year, today.month - 1));
      default:
        return 'Pick dates';
    }
  }
}

// ── Period row ────────────────────────────────────────────────────────────────

class _RangeRow extends StatelessWidget {
  final _RangeItem item;
  final bool locked;
  final VoidCallback onTap;

  const _RangeRow({
    required this.item,
    required this.locked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            Expanded(
              child: Text(
                item.label,
                style: AppTextStyles.bodyLarge.copyWith(
                  color: locked ? AppColors.textMuted : AppColors.textPrimary,
                ),
              ),
            ),
            if (locked)
              const Icon(Icons.lock_outline_rounded,
                  size: 16, color: AppColors.textMuted)
            else ...[
              Text(item.hint, style: AppTextStyles.bodySmall),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.textSecondary),
            ],
          ],
        ),
      ),
    );
  }
}
