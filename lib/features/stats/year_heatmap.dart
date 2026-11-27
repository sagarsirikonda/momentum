import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/daily_log_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// GitHub-style grid of one calendar year: one column per week (Mon–Sun),
/// each day shaded by that day's score. Tap a past day to open its log.
class YearHeatmap extends ConsumerStatefulWidget {
  const YearHeatmap({super.key});

  @override
  ConsumerState<YearHeatmap> createState() => _YearHeatmapState();
}

class _YearHeatmapState extends ConsumerState<YearHeatmap> {
  static const double _cell = 12;
  static const double _gap = 3;
  static const double _step = _cell + _gap;
  static const double _dayLabelWidth = 22;

  final _fmt = DateFormat('yyyy-MM-dd');
  final _scroll = ScrollController();
  int _year = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToToday());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// First grid date: the Monday on or before 1 Jan.
  DateTime _gridStart(int year) {
    final jan1 = DateTime(year, 1, 1);
    return DateTime(year, 1, 1 - (jan1.weekday - 1));
  }

  int _weekCount(int year) {
    final start = _gridStart(year);
    final dec31 = DateTime(year, 12, 31);
    final days = DateTime.utc(dec31.year, dec31.month, dec31.day)
        .difference(DateTime.utc(start.year, start.month, start.day))
        .inDays;
    return days ~/ 7 + 1;
  }

  /// Keep the current week in view (otherwise the grid would open on January).
  void _scrollToToday() {
    if (!mounted || !_scroll.hasClients) return;
    final now = DateTime.now();
    if (_year != now.year) {
      _scroll.jumpTo(0);
      return;
    }
    final start = _gridStart(_year);
    final dayIndex = DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(start.year, start.month, start.day))
        .inDays;
    final week = dayIndex ~/ 7;
    final pos = _scroll.position;
    final target = ((week + 1) * _step + 8 - pos.viewportDimension)
        .clamp(0.0, pos.maxScrollExtent);
    _scroll.jumpTo(target);
  }

  void _changeYear(int delta) {
    setState(() => _year += delta);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToToday());
  }

  Color _colorFor(DailyLog? log, {required bool future}) {
    if (future) return AppColors.borderSubtle.withValues(alpha: 0.5);
    if (log == null) return AppColors.surfaceElevated;
    final s = log.score;
    if (s >= 75) return AppColors.accent;
    if (s >= 50) return AppColors.accent.withValues(alpha: 0.7);
    if (s >= 25) return AppColors.accent.withValues(alpha: 0.45);
    return AppColors.accent.withValues(alpha: 0.25);
  }

  @override
  Widget build(BuildContext context) {
    final logs = ref.watch(dailyLogsProvider);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = _gridStart(_year);
    final weeks = _weekCount(_year);

    // Earliest year with data limits the "previous year" arrow.
    final earliestYear = logs.keys.isEmpty
        ? now.year
        : logs.keys
            .map((d) => int.tryParse(d.substring(0, 4)) ?? now.year)
            .reduce((a, b) => a < b ? a : b);

    // Stats for the selected year (up to today).
    var activeDays = 0;
    var bestRun = 0;
    var run = 0;
    for (var d = DateTime(_year, 1, 1);
        d.year == _year && !d.isAfter(today);
        d = DateTime(d.year, d.month, d.day + 1)) {
      if (logs.containsKey(_fmt.format(d))) {
        activeDays++;
        run++;
        if (run > bestRun) bestRun = run;
      } else {
        run = 0;
      }
    }

    // Week columns + month labels positioned over the week holding the 1st.
    final columns = <Widget>[];
    final monthLabels = <Widget>[];
    for (var w = 0; w < weeks; w++) {
      final cells = <Widget>[];
      for (var d = 0; d < 7; d++) {
        final date = DateTime(start.year, start.month, start.day + w * 7 + d);
        final inYear = date.year == _year;
        if (inYear && date.day == 1) {
          monthLabels.add(Positioned(
            left: w * _step,
            child: Text(DateFormat('MMM').format(date),
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textMuted, fontSize: 10)),
          ));
        }
        final future = date.isAfter(today);
        final key = _fmt.format(date);
        final log = logs[key];
        cells.add(Padding(
          padding: EdgeInsets.only(bottom: d < 6 ? _gap : 0),
          child: inYear
              ? GestureDetector(
                  onTap: future
                      ? null
                      : () => context.push('/calendar/log?date=$key'),
                  child: Container(
                    width: _cell,
                    height: _cell,
                    decoration: BoxDecoration(
                      color: _colorFor(log, future: future),
                      borderRadius: BorderRadius.circular(2),
                      border: DateUtils.isSameDay(date, today)
                          ? Border.all(color: AppColors.textSecondary)
                          : null,
                    ),
                  ),
                )
              : const SizedBox(width: _cell, height: _cell),
        ));
      }
      columns.add(Padding(
        padding: const EdgeInsets.only(right: _gap),
        child: Column(children: cells),
      ));
    }

    Widget dayLabel(String t) => SizedBox(
          height: _step,
          child: Text(t,
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textMuted, fontSize: 9)),
        );

    Widget arrow(IconData icon, bool enabled, int delta) => InkWell(
          onTap: enabled ? () => _changeYear(delta) : null,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(icon,
                size: 18,
                color: enabled ? AppColors.textSecondary : AppColors.textDisabled),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Year activity',
                  style: AppTextStyles.labelMedium
                      .copyWith(color: AppColors.textMuted)),
            ),
            arrow(Icons.chevron_left_rounded, _year > earliestYear, -1),
            Text('$_year',
                style: AppTextStyles.labelMedium
                    .copyWith(color: AppColors.textSecondary)),
            arrow(Icons.chevron_right_rounded, _year < now.year, 1),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Mon / Wed / Fri labels
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: SizedBox(
                width: _dayLabelWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    dayLabel('Mon'),
                    dayLabel(''),
                    dayLabel('Wed'),
                    dayLabel(''),
                    dayLabel('Fri'),
                    dayLabel(''),
                    dayLabel(''),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: weeks * _step,
                      height: 16,
                      child: Stack(children: monthLabels),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: columns,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                '$activeDays active days · best run $bestRun',
                style:
                    AppTextStyles.caption.copyWith(color: AppColors.textMuted),
              ),
            ),
            Text('Less ',
                style:
                    AppTextStyles.caption.copyWith(color: AppColors.textMuted)),
            for (final c in [
              AppColors.surfaceElevated,
              AppColors.accent.withValues(alpha: 0.25),
              AppColors.accent.withValues(alpha: 0.45),
              AppColors.accent.withValues(alpha: 0.7),
              AppColors.accent,
            ])
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.only(right: 2),
                decoration: BoxDecoration(
                    color: c, borderRadius: BorderRadius.circular(2)),
              ),
            Text(' More',
                style:
                    AppTextStyles.caption.copyWith(color: AppColors.textMuted)),
          ],
        ),
      ],
    );
  }
}
