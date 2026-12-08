import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/daily_log_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';

final _fmt = DateFormat('yyyy-MM-dd');

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime _addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

int _daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
    .difference(DateTime.utc(a.year, a.month, a.day))
    .inDays;

/// The period shown on screen plus the period it's compared against.
class _Period {
  final String title; // "This week"
  final DateTime start;
  final DateTime end; // inclusive; may be in the future (rest of this week)
  final DateTime prevStart;
  final DateTime prevEnd;
  final String compareLabel; // "vs last week"

  const _Period({
    required this.title,
    required this.start,
    required this.end,
    required this.prevStart,
    required this.prevEnd,
    required this.compareLabel,
  });

  int get length => _daysBetween(start, end) + 1;

  String get datesLabel {
    final sameYear = start.year == end.year;
    final sameMonth = sameYear && start.month == end.month;
    if (start == end) return DateFormat('d MMM yyyy').format(start);
    final left =
        DateFormat(sameMonth ? 'd' : (sameYear ? 'd MMM' : 'd MMM yyyy'))
            .format(start);
    final right = DateFormat(sameYear && start.year == DateTime.now().year
            ? 'd MMM'
            : 'd MMM yyyy')
        .format(end);
    return '$left – $right';
  }
}

_Period _resolvePeriod(String range, String? customStart, String? customEnd) {
  final today = _day(DateTime.now());

  switch (range) {
    case 'custom':
      if (customStart != null && customEnd != null) {
        final s = DateTime.parse(customStart);
        final e = DateTime.parse(customEnd);
        final len = _daysBetween(s, e) + 1;
        return _Period(
          title: 'Custom range',
          start: s,
          end: e,
          prevStart: _addDays(s, -len),
          prevEnd: _addDays(s, -1),
          compareLabel: len == 1 ? 'vs previous day' : 'vs previous $len days',
        );
      }
      break;
    case 'last_week':
      final start = _addDays(today, -(today.weekday - 1) - 7);
      return _Period(
        title: 'Last week',
        start: start,
        end: _addDays(start, 6),
        prevStart: _addDays(start, -7),
        prevEnd: _addDays(start, -1),
        compareLabel: 'vs the week before',
      );
    case 'this_month':
      final start = DateTime(today.year, today.month, 1);
      return _Period(
        title: 'This month',
        start: start,
        end: DateTime(today.year, today.month + 1, 0),
        prevStart: DateTime(today.year, today.month - 1, 1),
        prevEnd: _addDays(start, -1),
        compareLabel: 'vs last month',
      );
    case 'last_month':
      final start = DateTime(today.year, today.month - 1, 1);
      return _Period(
        title: 'Last month',
        start: start,
        end: DateTime(today.year, today.month, 0),
        prevStart: DateTime(today.year, today.month - 2, 1),
        prevEnd: _addDays(start, -1),
        compareLabel: 'vs the month before',
      );
  }

  // this_week (also the fallback)
  final start = _addDays(today, -(today.weekday - 1));
  return _Period(
    title: 'This week',
    start: start,
    end: _addDays(start, 6),
    prevStart: _addDays(start, -7),
    prevEnd: _addDays(start, -1),
    compareLabel: 'vs last week',
  );
}

List<DailyLog> _logsIn(Map<String, DailyLog> all, DateTime s, DateTime e) {
  final from = _fmt.format(s);
  final to = _fmt.format(e);
  return all.values
      .where((l) => l.date.compareTo(from) >= 0 && l.date.compareTo(to) <= 0)
      .toList();
}

int? _avgScore(List<DailyLog> logs) => logs.isEmpty
    ? null
    : (logs.fold(0, (sum, l) => sum + l.score) / logs.length).round();

// ── Screen ────────────────────────────────────────────────────────────────────

class PeriodSummaryScreen extends ConsumerWidget {
  final String range;

  /// 'yyyy-MM-dd' bounds, used only when [range] is 'custom'.
  final String? customStart;
  final String? customEnd;

  const PeriodSummaryScreen({
    super.key,
    required this.range,
    this.customStart,
    this.customEnd,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = _resolvePeriod(range, customStart, customEnd);
    final allLogs = ref.watch(dailyLogsProvider);
    final logs = _logsIn(allLogs, period.start, period.end);
    final prevLogs = _logsIn(allLogs, period.prevStart, period.prevEnd);

    final subtitle = period.title == 'Custom range'
        ? period.datesLabel
        : '${period.title} · ${period.datesLabel}';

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Summary',
              style: AppTextStyles.labelLarge
                  .copyWith(color: AppColors.textSecondary),
            ),
            Text(
              subtitle,
              style:
                  AppTextStyles.bodySmall.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: logs.isEmpty
            ? const _EmptyBody()
            : _SummaryBody(period: period, logs: logs, prevLogs: prevLogs),
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyBody extends StatelessWidget {
  const _EmptyBody();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      children: [
        AppCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                const Icon(Icons.bar_chart_rounded,
                    size: 40, color: AppColors.textMuted),
                const SizedBox(height: 16),
                Text(
                  'No activity data yet',
                  style: AppTextStyles.labelLarge
                      .copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
                Text(
                  'Complete tasks and log routines to\nbuild your activity history.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),
        const _ActionButtons(),
      ],
    );
  }
}

// ── Summary body (score first) ────────────────────────────────────────────────

class _SummaryBody extends StatelessWidget {
  final _Period period;
  final List<DailyLog> logs;
  final List<DailyLog> prevLogs;

  const _SummaryBody({
    required this.period,
    required this.logs,
    required this.prevLogs,
  });

  @override
  Widget build(BuildContext context) {
    final today = _day(DateTime.now());
    final byDate = {for (final l in logs) l.date: l};

    // A day's log is written at the daily reset, so today (and anything after)
    // is still "in progress" and doesn't count toward the denominator.
    final points = <_DayPoint>[];
    var closedDays = 0;
    for (var i = 0; i < period.length; i++) {
      final date = _addDays(period.start, i);
      final open = !date.isBefore(today);
      if (!open) closedDays++;
      points.add(_DayPoint(
        date: date,
        score: byDate[_fmt.format(date)]?.score,
        open: open,
      ));
    }

    final avg = _avgScore(logs)!;
    final prevAvg = _avgScore(prevLogs);
    final delta = prevAvg == null ? null : avg - prevAvg;

    final activeDays = logs.length;
    final tasksDone = logs.fold(0, (sum, l) => sum + l.tasksCompleted);
    final tasksAssigned = logs.fold(0, (sum, l) => sum + l.tasks.length);
    final routineSessions = logs.fold(0, (sum, l) => sum + l.routinesLogged);
    final streakDays = logs.where((l) => l.streakDay).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      children: [
        // ── Headline score ───────────────────────────────────────────────
        Center(
          child: Column(
            children: [
              Text(
                '$avg',
                style: AppTextStyles.displayLarge.copyWith(
                  fontSize: 64,
                  height: 1,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'average score',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 4),
              Text(
                delta == null
                    ? 'no data ${period.compareLabel.substring(3)}'
                    : '${delta > 0 ? '+' : delta < 0 ? '−' : '±'}'
                        '${delta.abs()} ${period.compareLabel}',
                style: AppTextStyles.caption.copyWith(
                  color: delta == null || delta == 0
                      ? AppColors.textMuted
                      : delta > 0
                          ? AppColors.success
                          : AppColors.error,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // ── Daily score line ─────────────────────────────────────────────
        SizedBox(
          height: 64,
          child: CustomPaint(
            painter: _ScoreLinePainter(points),
            size: Size.infinite,
          ),
        ),
        const SizedBox(height: 6),
        _AxisLabels(points: points),
        const SizedBox(height: 24),

        // ── Stat tiles ───────────────────────────────────────────────────
        Row(
          children: [
            Expanded(
              child: _Tile(
                value: '$activeDays',
                outOf: closedDays > 0 ? '$closedDays' : null,
                label: 'Active days',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Tile(
                value: '$tasksDone',
                outOf: tasksAssigned > 0 ? '$tasksAssigned' : null,
                label: 'Tasks done',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child:
                  _Tile(value: '$routineSessions', label: 'Routine sessions'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Tile(value: '$streakDays', label: 'Streak days'),
            ),
          ],
        ),

        const SizedBox(height: 32),
        const _ActionButtons(),
      ],
    );
  }
}

// ── Daily score line ──────────────────────────────────────────────────────────

class _DayPoint {
  final DateTime date;
  final int? score; // null → no log that day
  final bool open; // today or later — not closed yet

  const _DayPoint(
      {required this.date, required this.score, required this.open});
}

class _ScoreLinePainter extends CustomPainter {
  final List<_DayPoint> points;

  _ScoreLinePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final n = points.length;
    final dense = n > 14;
    final r = dense ? 1.8 : 3.0;
    const pad = 6.0;
    final baseline = size.height - r;

    double xAt(int i) =>
        n == 1 ? size.width / 2 : pad + i * (size.width - 2 * pad) / (n - 1);
    double yAt(int score) =>
        r + (1 - score.clamp(0, 100) / 100) * (baseline - r - 6);

    final line = Path();
    var started = false;
    for (var i = 0; i < n; i++) {
      final s = points[i].score;
      if (s == null) continue;
      final o = Offset(xAt(i), yAt(s));
      started ? line.lineTo(o.dx, o.dy) : line.moveTo(o.dx, o.dy);
      started = true;
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );

    final dot = Paint()..color = AppColors.accent;
    final missed = Paint()..color = AppColors.border;
    final open = Paint()
      ..color = AppColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < n; i++) {
      final p = points[i];
      if (p.score != null) {
        canvas.drawCircle(Offset(xAt(i), yAt(p.score!)), r, dot);
      } else if (p.open) {
        canvas.drawCircle(Offset(xAt(i), baseline), r * 0.8, open);
      } else {
        canvas.drawCircle(Offset(xAt(i), baseline), r * 0.8, missed);
      }
    }
  }

  @override
  bool shouldRepaint(_ScoreLinePainter old) => old.points != points;
}

/// Weekday initials for a week; first / middle / last dates for longer ranges.
class _AxisLabels extends StatelessWidget {
  final List<_DayPoint> points;

  const _AxisLabels({required this.points});

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.caption.copyWith(color: AppColors.textMuted);
    if (points.length <= 7) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Row(
          mainAxisAlignment: points.length == 1
              ? MainAxisAlignment.center
              : MainAxisAlignment.spaceBetween,
          children: [
            for (final p in points)
              SizedBox(
                width: 12,
                child: Text(DateFormat('E').format(p.date).substring(0, 1),
                    textAlign: TextAlign.center, style: style),
              ),
          ],
        ),
      );
    }
    final f = DateFormat('d MMM');
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(f.format(points.first.date), style: style),
        Text(f.format(points[points.length ~/ 2].date), style: style),
        Text(f.format(points.last.date), style: style),
      ],
    );
  }
}

// ── Stat tile ─────────────────────────────────────────────────────────────────

class _Tile extends StatelessWidget {
  final String value;
  final String? outOf;
  final String label;

  const _Tile({required this.value, required this.label, this.outOf});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: value,
              style: AppTextStyles.headingSmall
                  .copyWith(color: AppColors.textPrimary),
              children: [
                if (outOf != null)
                  TextSpan(
                    text: ' / $outOf',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textMuted),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(label,
              style:
                  AppTextStyles.caption.copyWith(color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

// ── Action buttons ────────────────────────────────────────────────────────────

class _ActionButtons extends StatelessWidget {
  const _ActionButtons();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AppButton.ghost(
            label: 'Back to record',
            fullWidth: true,
            onPressed: () => context.pop(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AppButton.secondary(
            label: 'View calendar',
            fullWidth: true,
            onPressed: () => context.go('/calendar'),
          ),
        ),
      ],
    );
  }
}
