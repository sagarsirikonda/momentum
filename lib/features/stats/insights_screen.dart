import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/hive_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_components.dart';
import '../ai/ai_ask.dart';
import 'insights_data.dart';

/// Insights (Pro): what the user's own history says about their habits.
/// Non-Pro users see a preview of what they'd get and the lifetime purchase.
class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  int _days = 30;

  static const _periods = [
    (7, 'Week'),
    (30, 'Month'),
    (90, '3 months'),
    (365, 'Year')
  ];

  InsightsData _compute(int days) => InsightsData.compute(
        days: days,
        logs: ref.watch(dailyLogsProvider),
        tasks: ref.watch(tasksProvider),
        recovery: ref.watch(recoveryTasksProvider),
        routines: ref.watch(routinesProvider),
        templates: ref.watch(repeatTemplatesProvider),
        suggestionState: HiveService.instance.getSuggestionState,
        longestStreakEver: ref.watch(streakProvider).longest,
      );

  @override
  Widget build(BuildContext context) {
    final isPro = ref.watch(userSettingsProvider).isPro;
    if (!isPro) {
      return _LockedInsights(
        preview: _compute(30).trend,
        onGetPro: () => context.push('/settings/subscription'),
      );
    }

    final data = _compute(_days);
    final streak = ref.watch(streakProvider);

    final sections = <Widget>[
      const AskYourAiCard(),
      _PeriodPills(
        periods: _periods,
        selected: _days,
        onSelect: (d) => setState(() => _days = d),
      ),
      if (data.isEmpty)
        AppCard(
          child: Text(
            'No active days in this period yet. Insights fill in as you complete tasks and log routines.',
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary, height: 1.5),
          ),
        )
      else ...[
        _ReviewCard(data: data),
        _Section(
          title: 'Momentum trend',
          detail: switch (data.trendWindow) {
            1 => 'Daily score',
            30 => '30-day average',
            _ => '7-day average',
          },
          child: _TrendCard(data: data),
        ),
        _Section(title: 'Your rhythm', child: _RhythmCard(data: data)),
        if (data.effort.values.any((e) => e.total > 0))
          _Section(title: 'Effort balance', child: _EffortCard(data: data)),
        _Section(title: 'Follow-through', child: _FollowThrough(data: data)),
        if (data.routines.isNotEmpty)
          _Section(
            title: 'Routine reliability',
            child: GroupCard(children: [
              for (final r in data.routines) _RoutineRow(r: r),
            ]),
          ),
        _Section(
          title: 'Streak history',
          detail: 'current ${streak.current} · best ${streak.longest}',
          child: _StreakCard(data: data),
        ),
        if (data.habits.isNotEmpty)
          _Section(
            title: 'Repeat habits',
            child: GroupCard(children: [
              for (final h in data.habits) _HabitRow(h: h),
            ]),
          ),
        _Section(title: 'Personal bests', child: _Bests(b: data.bests)),
      ],
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            const _Header(
              title: 'Insights',
              trailing: AppTag('PRO', tone: TagTone.violet),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < sections.length; i++) ...[
              if (i > 0) SizedBox(height: i == 2 ? 18 : (i == 1 ? 24 : 28)),
              sections[i],
            ],
          ],
        ),
      ),
    );
  }
}

// ── Shared bits ───────────────────────────────────────────────────────────────

String _mins(int m) {
  final h = m ~/ 60, r = m % 60;
  if (h > 0 && r > 0) return '${h}h ${r}m';
  if (h > 0) return '${h}h';
  return '${r}m';
}

class _Header extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const _Header({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        const SizedBox(width: 2),
        Expanded(child: Text(title, style: AppTextStyles.displayMedium)),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String? detail;
  final Widget child;

  const _Section({required this.title, this.detail, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: title, detail: detail),
        const SizedBox(height: 12),
        child,
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? border;

  const _Panel({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.cardLarge),
        border: Border.all(color: border ?? AppColors.border),
      ),
      child: child,
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  final bool warning;

  const _Note(this.text, {this.warning = false});

  @override
  Widget build(BuildContext context) {
    if (!warning) {
      return Text(text,
          style: AppTextStyles.bodySmall
              .copyWith(color: const Color(0xFFC9C5D6), height: 1.45));
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.warningWash,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 6),
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
                color: AppColors.warning, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: AppTextStyles.bodySmall
                    .copyWith(color: const Color(0xFFE6DCC8), height: 1.45)),
          ),
        ],
      ),
    );
  }
}

// ── Period pills ──────────────────────────────────────────────────────────────

class _PeriodPills extends StatelessWidget {
  final List<(int, String)> periods;
  final int selected;
  final ValueChanged<int> onSelect;

  const _PeriodPills({
    required this.periods,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          for (final (days, label) in periods)
            Expanded(
              child: Semantics(
                button: true,
                selected: days == selected,
                child: GestureDetector(
                  onTap: () => onSelect(days),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: days == selected ? AppGradients.primary : null,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      label,
                      style: AppTextStyles.labelLarge.copyWith(
                        color: days == selected
                            ? AppColors.onAccent
                            : const Color(0xFFC9C5D6),
                        fontWeight: days == selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── 1 · Review ────────────────────────────────────────────────────────────────

class _ReviewCard extends StatelessWidget {
  final InsightsData data;

  const _ReviewCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final change = (data.avgScore != null && data.prevAvgScore != null)
        ? data.avgScore! - data.prevAvgScore!
        : null;
    Widget tile(String value, String label, {Widget? extra}) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.background.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: AppTextStyles.headingMedium.copyWith(fontSize: 20)),
                const SizedBox(height: 2),
                Row(children: [
                  Flexible(
                    child: Text(label,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.textSecondary)),
                  ),
                  if (extra != null) ...[const SizedBox(width: 4), extra],
                ]),
              ],
            ),
          ),
        );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('LAST ${data.days} DAYS IN REVIEW',
              style: AppTextStyles.labelSmall.copyWith(letterSpacing: 0.6)),
          const SizedBox(height: 10),
          Text(data.reviewSentence,
              style: AppTextStyles.headingSmall
                  .copyWith(fontSize: 18, height: 1.35)),
          const SizedBox(height: 14),
          Row(
            children: [
              tile(
                data.avgScore?.toString() ?? '—',
                'Avg score',
                extra: change == null || change == 0
                    ? null
                    : Text(
                        '${change > 0 ? '+' : '−'}${change.abs()}',
                        style: AppTextStyles.caption.copyWith(
                            color: change > 0
                                ? AppColors.success
                                : AppColors.error),
                      ),
              ),
              const SizedBox(width: 8),
              tile('${data.activeDays}/${data.days}', 'Active days'),
              const SizedBox(width: 8),
              tile('${data.longestRun}', 'Longest run'),
            ],
          ),
        ],
      ),
    );
  }
}

// ── 2 · Trend ─────────────────────────────────────────────────────────────────

class _TrendCard extends StatelessWidget {
  final InsightsData data;

  const _TrendCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final f = data.days <= 7
        ? DateFormat('EEE')
        : data.days >= 365
            ? DateFormat('MMM')
            : DateFormat('d MMM');
    final mid = data.start.add(Duration(days: data.days ~/ 2));
    final (cur, before) = switch (data.days) {
      <= 7 => ('This week', 'Week before'),
      <= 31 => ('Last ${data.days} days', '${data.days} days before'),
      < 365 => ('Last 3 months', '3 months before'),
      _ => ('Last 12 months', 'Year before'),
    };
    Widget legend(Widget mark, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            mark,
            const SizedBox(width: 6),
            Text(label,
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary)),
          ],
        );
    return _Panel(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 130,
            child: CustomPaint(
              painter: _TrendPainter(data.trend, data.prevTrend),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final d in [data.start, mid, data.end])
                Text(f.format(d),
                    style: AppTextStyles.caption.copyWith(fontSize: 11)),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            children: [
              legend(
                  Container(
                      width: 14,
                      height: 3,
                      decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(2))),
                  cur),
              legend(
                  Container(
                      width: 14, height: 2, color: AppColors.textDisabled),
                  before),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<double> current;
  final List<double> previous;

  _TrendPainter(this.current, this.previous);

  Offset _pt(int i, double v, Size s, int n) => Offset(
        n == 1 ? s.width / 2 : i * s.width / (n - 1),
        s.height - (v.clamp(0, 100) / 100) * (s.height - 6) - 3,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = AppColors.borderSubtle
      ..strokeWidth = 1;
    for (final f in [0.0, 0.5, 1.0]) {
      final y = 3 + f * (size.height - 6);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (current.isEmpty) return;

    // previous period: dashed
    final prev = Paint()
      ..color = AppColors.textDisabled
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < previous.length - 1; i += 2) {
      canvas.drawLine(_pt(i, previous[i], size, previous.length),
          _pt(i + 1, previous[i + 1], size, previous.length), prev);
    }

    final line = Path();
    for (var i = 0; i < current.length; i++) {
      final p = _pt(i, current[i], size, current.length);
      i == 0 ? line.moveTo(p.dx, p.dy) : line.lineTo(p.dx, p.dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = AppColors.accentWash);
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.accent
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    // Few points (a week): mark each day.
    if (current.length <= 7) {
      final dot = Paint()..color = AppColors.accent;
      for (var i = 0; i < current.length; i++) {
        canvas.drawCircle(_pt(i, current[i], size, current.length), 3.5, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.current != current || old.previous != previous;
}

// ── 3 · Rhythm ────────────────────────────────────────────────────────────────

class _RhythmCard extends StatelessWidget {
  final InsightsData data;

  const _RhythmCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final avgs = data.weekdayAvg;
    final best =
        avgs.whereType<double>().fold<double>(0, (a, b) => b > a ? b : a);
    final sweet = data.sweetSpot;
    final rates = [for (final b in sweet) b.rate];
    final bestRate =
        rates.whereType<double>().fold<double>(-1, (a, b) => b > a ? b : a);

    Widget heading(String a, String b) => Row(
          children: [
            Expanded(
                child: Text(a,
                    style: AppTextStyles.bodyMedium
                        .copyWith(fontWeight: FontWeight.w600))),
            Text(b,
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary)),
          ],
        );

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading('Best days', 'avg score'),
          const SizedBox(height: 10),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 7; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(avgs[i] == null ? '–' : '${avgs[i]!.round()}',
                            style: AppTextStyles.caption.copyWith(
                                fontSize: 10, color: AppColors.textSecondary)),
                        const SizedBox(height: 4),
                        Container(
                          height:
                              avgs[i] == null ? 4 : 4 + (avgs[i]! / 100) * 66,
                          decoration: BoxDecoration(
                            gradient: avgs[i] != null && avgs[i] == best
                                ? const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                        AppColors.accentLight,
                                        AppColors.accent
                                      ])
                                : null,
                            color: avgs[i] != null && avgs[i] == best
                                ? null
                                : const Color(0xFF3A4F8E),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < 7; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Text(const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][i],
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption.copyWith(fontSize: 11)),
                ),
              ],
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1),
          ),
          heading('Your sweet spot', 'tasks finished'),
          const SizedBox(height: 2),
          Text('By how many tasks you planned that day',
              style: AppTextStyles.caption.copyWith(fontSize: 11)),
          const SizedBox(height: 8),
          for (var i = 0; i < 4; i++)
            Builder(builder: (_) {
              final r = rates[i];
              final best = r != null && r == bestRate;
              final style = AppTextStyles.caption.copyWith(
                color: best ? AppColors.textPrimary : AppColors.textSecondary,
                fontWeight: best ? FontWeight.w700 : FontWeight.w400,
              );
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 66,
                      child:
                          Text(InsightsData.sweetSpotLabels[i], style: style),
                    ),
                    Expanded(
                      child: AppProgressBar(value: r ?? 0, height: 8),
                    ),
                    SizedBox(
                      width: 38,
                      child: Text(r == null ? '–' : '${(r * 100).round()}%',
                          textAlign: TextAlign.right, style: style),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 4),
          Row(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: i == 0
                        ? Alignment.centerLeft
                        : i == 3
                            ? Alignment.centerRight
                            : Alignment.center,
                    child: Text(
                        '${InsightsData.sweetSpotLabels[i]}: ${sweet[i].days}d',
                        style: AppTextStyles.caption.copyWith(fontSize: 11)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _Note(data.sweetSpotSentence ??
              'Plan tasks on a few more days to find your sweet spot.'),
        ],
      ),
    );
  }
}

// ── 4 · Effort ────────────────────────────────────────────────────────────────

class _EffortCard extends StatelessWidget {
  final InsightsData data;

  const _EffortCard({required this.data});

  @override
  Widget build(BuildContext context) {
    const labels = {
      TaskEffort.low: 'Low',
      TaskEffort.medium: 'Medium',
      TaskEffort.high: 'High',
    };
    final high = data.effort[TaskEffort.high]!;
    final highRate = high.total == 0 ? 1.0 : high.done / high.total;
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final e in TaskEffort.values)
            if (data.effort[e]!.total > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Builder(builder: (_) {
                  final v = data.effort[e]!;
                  final rate = v.done / v.total;
                  final low = rate < 0.5;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(labels[e]!,
                                style: AppTextStyles.bodyMedium
                                    .copyWith(fontWeight: FontWeight.w600)),
                          ),
                          Text('${v.total} tasks · ',
                              style: AppTextStyles.bodySmall),
                          Text('${(rate * 100).round()}%',
                              style: AppTextStyles.bodySmall.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: low
                                      ? AppColors.warning
                                      : AppColors.textPrimary)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      AppProgressBar(value: rate),
                    ],
                  );
                }),
              ),
          if (high.total >= 3 && highRate < 0.5)
            _Note(
              'You finish ${(highRate * 100).round()}% of high-effort tasks. '
              'Plan fewer of them per day, earlier in the day.',
              warning: true,
            )
          else
            const _Note(
                'Share of planned tasks finished on the day, by effort.'),
        ],
      ),
    );
  }
}

// ── 5 · Follow-through ────────────────────────────────────────────────────────

class _FollowThrough extends StatelessWidget {
  final InsightsData data;

  const _FollowThrough({required this.data});

  @override
  Widget build(BuildContext context) {
    final onDay = data.plannedTasks == 0
        ? null
        : (data.doneOnDay * 100 / data.plannedTasks).round();
    final slipped = data.plannedTasks - data.doneOnDay;
    Widget stat(String value, String label) => Expanded(
          child: _Panel(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: AppTextStyles.headingMedium.copyWith(fontSize: 24)),
                const SizedBox(height: 2),
                Text(label, style: AppTextStyles.bodySmall),
              ],
            ),
          ),
        );
    final lv = data.recoveryByLevel;
    final total = lv.values.fold(0, (a, b) => a + b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          stat(onDay == null ? '—' : '$onDay%', 'done on the day planned'),
          const SizedBox(width: 10),
          stat('$slipped', slipped == 1 ? 'task slipped' : 'tasks slipped'),
        ]),
        const SizedBox(height: 10),
        _Panel(
          border: AppColors.violet.withValues(alpha: 0.22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text('Recovery',
                      style: AppTextStyles.bodyMedium
                          .copyWith(fontWeight: FontWeight.w600)),
                ),
                Text(
                  data.recoveryAssigned == 0
                      ? 'nothing to recover'
                      : '${data.recoveryDone} of ${data.recoveryAssigned} recovered',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textSecondary),
                ),
              ]),
              if (total > 0) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: SizedBox(
                    height: 10,
                    child: Row(children: [
                      for (final (lvl, color) in [
                        (1, AppColors.violet),
                        (2, AppColors.violetBorder),
                        (3, const Color(0xFF5E5490)),
                      ])
                        if (lv[lvl]! > 0)
                          Expanded(
                            flex: lv[lvl]!,
                            child: Container(
                                margin: const EdgeInsets.only(right: 2),
                                color: color),
                          ),
                    ]),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Level 1 · ${lv[1]}    Level 2 · ${lv[2]}    Level 3 · ${lv[3]}',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textSecondary),
                ),
              ],
              if (data.slippingTitle != null) ...[
                const SizedBox(height: 10),
                Text.rich(
                  TextSpan(
                    text: 'Keeps slipping: ',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: const Color(0xFFC9C5D6)),
                    children: [
                      TextSpan(
                        text: data.slippingTitle,
                        style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: ' (${data.slippingCount} times)'),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ── 6 · Routines ──────────────────────────────────────────────────────────────

class _RoutineRow extends StatelessWidget {
  final RoutineInsight r;

  const _RoutineRow({required this.r});

  @override
  Widget build(BuildContext context) {
    final drift = r.avgStartDrift;
    final late = drift != null && drift >= 15;
    final driftText = drift == null
        ? 'no start times logged'
        : drift.abs() < 5
            ? 'starts on time'
            : drift > 0
                ? 'starts ${_mins(drift)} late'
                : 'starts ${_mins(-drift)} early';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text(r.name,
                  style: AppTextStyles.bodyLarge
                      .copyWith(fontWeight: FontWeight.w600)),
            ),
            Text('${r.loggedDays} of ${r.scheduledDays} days',
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary)),
          ]),
          const SizedBox(height: 8),
          AppProgressBar(value: r.loggedDays / r.scheduledDays),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: Text(
                r.avgMinutes == null
                    ? 'goal ${_mins(r.goalMinutes)}'
                    : 'avg ${_mins(r.avgMinutes!)} of ${_mins(r.goalMinutes)} goal',
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary),
              ),
            ),
            Text(driftText,
                style: AppTextStyles.caption.copyWith(
                    color: late ? AppColors.warning : AppColors.textSecondary)),
          ]),
        ],
      ),
    );
  }
}

// ── 7 · Streaks ───────────────────────────────────────────────────────────────

class _StreakCard extends StatelessWidget {
  final InsightsData data;

  const _StreakCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final f = DateFormat('d MMM');
    final runs = data.recentRuns;
    final growing = runs.length >= 2 &&
        [for (var i = 1; i < runs.length; i++) runs[i] > runs[i - 1]]
            .every((x) => x);
    final note = runs.isEmpty
        ? 'No streak days in this period yet.'
        : growing
            ? 'Your runs are getting longer: ${runs.join(' → ')} days.'
            : 'Recent runs: ${runs.join(', ')} days.';
    final perRow = data.days <= 31 ? data.days : (data.days <= 90 ? 30 : 53);
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(builder: (_, c) {
            const gap = 3.0;
            final cell = (c.maxWidth - gap * (perRow - 1)) / perRow;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final on in data.streakDays)
                  Container(
                    width: cell,
                    height: data.days <= 31 ? 22 : cell,
                    decoration: BoxDecoration(
                      color: on ? AppColors.accent : const Color(0xFF2E2B3A),
                      borderRadius: BorderRadius.circular(cell < 8 ? 2 : 4),
                    ),
                  ),
              ],
            );
          }),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(f.format(data.start),
                  style: AppTextStyles.caption.copyWith(fontSize: 11)),
              Text(f.format(data.end),
                  style: AppTextStyles.caption.copyWith(fontSize: 11)),
            ],
          ),
          const SizedBox(height: 10),
          _Note(note),
        ],
      ),
    );
  }
}

// ── 8 · Repeat habits ─────────────────────────────────────────────────────────

class _HabitRow extends StatelessWidget {
  final HabitInsight h;

  const _HabitRow({required this.h});

  @override
  Widget build(BuildContext context) {
    final (text, tone) = h.skippedInARow >= 3
        ? ('skipped ${h.skippedInARow} in a row', TagTone.warning)
        : h.offered == 0
            ? ('not offered yet', TagTone.neutral)
            : (
                'added ${h.added} of ${h.offered}',
                h.added / h.offered >= 0.7 ? TagTone.success : TagTone.neutral
              );
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          Expanded(
            child: Text(h.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium),
          ),
          const SizedBox(width: 10),
          AppTag(text, tone: tone, pill: true),
        ],
      ),
    );
  }
}

// ── 9 · Personal bests ────────────────────────────────────────────────────────

class _Bests extends StatelessWidget {
  final PersonalBests b;

  const _Bests({required this.b});

  @override
  Widget build(BuildContext context) {
    final day = DateFormat('EEE, d MMM');
    String week(DateTime s) {
      final e = s.add(const Duration(days: 6));
      return s.month == e.month
          ? '${s.day} – ${DateFormat('d MMM').format(e)}'
          : '${DateFormat('d MMM').format(s)} – ${DateFormat('d MMM').format(e)}';
    }

    Widget tile(String label, String value, String? unit, String sub) =>
        Expanded(
          child: AppCard(
            radius: AppRadii.card,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                Text.rich(TextSpan(
                  text: value,
                  style: AppTextStyles.headingMedium.copyWith(fontSize: 22),
                  children: [
                    if (unit != null)
                      TextSpan(
                          text: ' $unit',
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textMuted)),
                  ],
                )),
                Text(sub,
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
        );

    return Column(
      children: [
        Row(children: [
          tile('Best day', b.bestDayScore?.toString() ?? '—', null,
              b.bestDayDate == null ? '' : day.format(b.bestDayDate!)),
          const SizedBox(width: 10),
          tile('Best week', b.bestWeekAvg?.toString() ?? '—', 'avg',
              b.bestWeekStart == null ? '' : week(b.bestWeekStart!)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          tile('Longest streak', '${b.longestStreak}', 'days', 'all time'),
          const SizedBox(width: 10),
          tile('Most tasks in a day', b.mostTasks?.toString() ?? '—', null,
              b.mostTasksDate == null ? '' : day.format(b.mostTasksDate!)),
        ]),
      ],
    );
  }
}

// ── Before buying Pro ─────────────────────────────────────────────────────────

class _LockedInsights extends StatelessWidget {
  /// The user's real 30-day trend, shown blurred as a preview.
  final List<double> preview;
  final VoidCallback onGetPro;

  const _LockedInsights({required this.preview, required this.onGetPro});

  static const _features = [
    ('Monthly review', 'Your month in a sentence, with the numbers behind it'),
    ('Your rhythm', 'Your best days and the hours you finish most'),
    ('Effort balance', 'Which kinds of tasks you complete, and which slip'),
    ('Follow-through', 'How often you recover slipped tasks'),
    ('Routine reliability', 'Goal minutes and how far your start times drift'),
    ('Streaks and personal bests', 'Every run, best day and best week'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  const _Header(title: 'Insights'),
                  const SizedBox(height: 14),
                  _Panel(
                    padding: EdgeInsets.zero,
                    child: SizedBox(
                      height: 150,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ImageFiltered(
                              imageFilter:
                                  ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: CustomPaint(
                                    painter: _TrendPainter(preview, const [])),
                              ),
                            ),
                          ),
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppColors.background
                                    .withValues(alpha: 0.85),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.pill),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.lock_outline_rounded,
                                      size: 16, color: AppColors.violetText),
                                  const SizedBox(width: 8),
                                  Text('Built from your own history',
                                      style: AppTextStyles.labelLarge),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('See what actually works for you',
                      style: AppTextStyles.headingMedium
                          .copyWith(fontSize: 22, height: 1.25)),
                  const SizedBox(height: 6),
                  Text(
                    'Insights turns the days you\'ve already logged into clear answers about your habits.',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.textSecondary, height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  GroupCard(
                    children: [
                      for (final (title, sub) in _features)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: AppColors.accentWash,
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.chip + 2),
                                ),
                                child: const Icon(Icons.check_rounded,
                                    size: 18, color: AppColors.accentSoftText),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(title,
                                        style: AppTextStyles.bodyMedium
                                            .copyWith(
                                                fontWeight: FontWeight.w600)),
                                    Text(sub, style: AppTextStyles.bodySmall),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  AppButton(
                      label: 'Get lifetime Pro',
                      fullWidth: true,
                      onPressed: onGetPro),
                  const SizedBox(height: 8),
                  Text('One-time purchase · no subscription',
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
