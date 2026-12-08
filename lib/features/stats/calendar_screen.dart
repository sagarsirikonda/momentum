import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/scaffold_with_nav.dart';
import 'day_details.dart';
import 'score_colors.dart';
import '../../shared/widgets/app_card.dart';

/// Month view where each day is shaded by its score, with the selected day's
/// tasks and routines shown underneath.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  static final _key = DateFormat('yyyy-MM-dd');

  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selected = DateUtils.dateOnly(DateTime.now());

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _month.year == now.year && _month.month == now.month;
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      // Today stays selected on the current month; elsewhere pick a day.
      _selected = _isCurrentMonth ? DateUtils.dateOnly(DateTime.now()) : null;
    });
  }

  /// Leading blanks (Monday-first week), then each day of the month.
  List<DateTime?> _cells() {
    final first = DateTime(_month.year, _month.month, 1);
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    return [
      for (var i = 0; i < first.weekday - 1; i++) null,
      for (var d = 1; d <= days; d++) DateTime(_month.year, _month.month, d),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final logs = ref.watch(dailyLogsProvider);
    final todayScore = ref.watch(scoreProvider).today;
    final today = DateUtils.dateOnly(DateTime.now());

    // Score per day: saved logs, plus today's live score once it's above 0
    // (today's log is only written at the daily reset).
    int? scoreOf(DateTime d) {
      if (DateUtils.isSameDay(d, today)) {
        return todayScore > 0 ? todayScore : null;
      }
      return logs[_key.format(d)]?.score;
    }

    final cells = _cells();
    final monthScores = [
      for (final d in cells)
        if (d != null && scoreOf(d) != null) scoreOf(d)!,
    ];
    final summary = monthScores.isEmpty
        ? 'No active days yet'
        : '${monthScores.length} active '
            '${monthScores.length == 1 ? 'day' : 'days'} · average '
            '${(monthScores.reduce((a, b) => a + b) / monthScores.length).round()}';

    return _CalendarNavWrapper(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            // ── Month header ────────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(DateFormat('MMMM').format(_month),
                          style: AppTextStyles.displayMedium),
                      const SizedBox(height: 2),
                      Text(
                        _month.year == today.year
                            ? summary
                            : '${_month.year} · $summary',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                _MonthArrow(
                  icon: Icons.chevron_left_rounded,
                  label: 'Previous month',
                  onTap: () => _changeMonth(-1),
                ),
                const SizedBox(width: 6),
                _MonthArrow(
                  icon: Icons.chevron_right_rounded,
                  label: 'Next month',
                  onTap: _isCurrentMonth ? null : () => _changeMonth(1),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ── Month card: weekdays, grid, legend ─────────────────────
            AppCard(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                        Expanded(
                          child: Center(
                            child: Text(d,
                                style: AppTextStyles.labelMedium
                                    .copyWith(color: AppColors.textSecondary)),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // ── Day grid ───────────────────────────────────────────────
                  GridView.count(
                    crossAxisCount: 7,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      for (final d in cells)
                        d == null
                            ? const SizedBox.shrink()
                            : _DayCell(
                                date: d,
                                score: scoreOf(d),
                                isToday: DateUtils.isSameDay(d, today),
                                isFuture: d.isAfter(today),
                                isSelected: _selected != null &&
                                    DateUtils.isSameDay(d, _selected),
                                onTap: () => setState(() => _selected = d),
                              ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ScoreHeatLegend(
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Selected day ───────────────────────────────────────────
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadii.cardLarge),
                border: Border.all(color: AppColors.border),
              ),
              child: _selected == null
                  ? Text(
                      'Tap a day to see what you did.',
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.textSecondary),
                    )
                  : DayDetails(date: _selected!),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime date;
  final int? score;
  final bool isToday;
  final bool isFuture;
  final bool isSelected;
  final VoidCallback onTap;

  const _DayCell({
    required this.date,
    required this.score,
    required this.isToday,
    required this.isFuture,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = Text(
      '${date.day}',
      style: AppTextStyles.bodySmall.copyWith(
        color: isFuture ? AppColors.textDisabled : scoreHeatTextColor(score),
        fontWeight: isFuture ? FontWeight.w500 : FontWeight.w600,
      ),
    );

    // Selected: a light ring with a gap, so the day's own colour stays visible.
    return Semantics(
      button: !isFuture,
      selected: isSelected,
      label: DateFormat('EEEE d MMMM').format(date),
      child: GestureDetector(
        onTap: isFuture ? null : onTap,
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: isSelected ? AppColors.textPrimary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isFuture
                  ? Colors.transparent
                  : isToday && score == null
                      ? scoreHeatColor(null)
                      : scoreHeatColor(score),
              borderRadius: BorderRadius.circular(10),
              border: isToday && !isSelected
                  ? Border.all(color: AppColors.textSecondary)
                  : null,
            ),
            child: label,
          ),
        ),
      ),
    );
  }
}

class _MonthArrow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _MonthArrow({required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: label,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: enabled ? AppColors.surfaceCard : Colors.transparent,
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(
            icon,
            size: 22,
            color: enabled ? AppColors.textPrimary : AppColors.textDisabled,
          ),
        ),
      ),
    );
  }
}

/// Sets the calendar tab as active in the bottom nav.
class _CalendarNavWrapper extends ConsumerWidget {
  final Widget child;

  const _CalendarNavWrapper({required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(activeTabProvider.notifier).state = 1;
    });

    return ScaffoldWithNav(showNav: false, child: child);
  }
}
