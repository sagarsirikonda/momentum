import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/providers/app_providers.dart';
import '../../shared/widgets/scaffold_with_nav.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _currentMonth = DateTime(DateTime.now().year, DateTime.now().month);

  void _previousMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1);
    });
  }

  List<DateTime?> _buildCalendarDays() {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final startOffset = (firstDay.weekday - 1) % 7;
    final daysInMonth =
        DateTime(_currentMonth.year, _currentMonth.month + 1, 0).day;

    final cells = <DateTime?>[];
    for (int i = 0; i < startOffset; i++) {
      cells.add(null);
    }
    for (int d = 1; d <= daysInMonth; d++) {
      cells.add(DateTime(_currentMonth.year, _currentMonth.month, d));
    }
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return cells;
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final cells = _buildCalendarDays();
    final monthLabel = DateFormat('MMMM yyyy').format(_currentMonth);
    final isCurrentMonth = _currentMonth.year == today.year &&
        _currentMonth.month == today.month;
    const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    // Watch logged dates for the visible month from Firestore
    final loggedDatesAsync = ref.watch(loggedDatesProvider(
      (year: _currentMonth.year, month: _currentMonth.month),
    ));
    final loggedDates = loggedDatesAsync.value ?? {};

    // Today has activity if score > 0 (no log doc yet — it's written at reset)
    final todayScore = ref.watch(scoreProvider).today;
    final todayStr = DateFormat('yyyy-MM-dd').format(today);

    // Build the effective set: past log docs + today if active
    final effectiveDates = {
      ...loggedDates,
      if (isCurrentMonth && todayScore > 0) todayStr,
    };

    return _CalendarNavWrapper(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Month navigation
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded,
                        color: AppColors.textPrimary, size: 22),
                    onPressed: _previousMonth,
                  ),
                  Text(monthLabel, style: AppTextStyles.headingSmall),
                  IconButton(
                    icon: Icon(
                      Icons.chevron_right_rounded,
                      color: isCurrentMonth
                          ? AppColors.textMuted
                          : AppColors.textPrimary,
                      size: 22,
                    ),
                    onPressed: isCurrentMonth ? null : _nextMonth,
                  ),
                ],
              ),
            ),
            // Weekday headers
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: weekdays
                    .map((d) => Expanded(
                          child: Center(
                            child: Text(
                              d,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.textMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ))
                    .toList(),
              ),
            ),
            const SizedBox(height: 8),
            // Calendar grid
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  childAspectRatio: 1,
                ),
                itemCount: cells.length,
                itemBuilder: (context, index) {
                  final date = cells[index];
                  if (date == null) return const SizedBox.shrink();

                  final dateStr =
                      DateFormat('yyyy-MM-dd').format(date);
                  final isToday = date.year == today.year &&
                      date.month == today.month &&
                      date.day == today.day;
                  final isFuture =
                      date.isAfter(today) && !isToday;
                  final hasLog = effectiveDates.contains(dateStr);

                  return GestureDetector(
                    onTap: isFuture
                        ? null
                        : () => context
                            .push('/calendar/log?date=$dateStr'),
                    child: Opacity(
                      opacity: isFuture ? 0.3 : 1.0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: isToday
                              ? AppColors.surfaceElevated
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(4),
                          border: isToday
                              ? Border.all(
                                  color: AppColors.accent
                                      .withValues(alpha: 0.5),
                                )
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${date.day}',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: isToday
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                                fontWeight: isToday
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                            if (hasLog) ...[
                              const SizedBox(height: 2),
                              Container(
                                width: 4,
                                height: 4,
                                decoration: const BoxDecoration(
                                  color: AppColors.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
            // Legend
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('Logged day', style: AppTextStyles.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wrapper that sets the calendar tab as active in the bottom nav.
class _CalendarNavWrapper extends ConsumerWidget {
  final Widget child;

  const _CalendarNavWrapper({required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(activeTabProvider.notifier).state = 1;
    });

    return ScaffoldWithNav(
      showNav: false,
      child: child,
    );
  }
}
