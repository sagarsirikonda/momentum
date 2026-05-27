import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/daily_log_model.dart';
import '../../core/models/streak_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';

// ── Screen ────────────────────────────────────────────────────────────────────

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  int _days = 30;

  ({String start, String end}) get _range {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day);
    final start = end.subtract(Duration(days: _days - 1));
    final fmt = DateFormat('yyyy-MM-dd');
    return (start: fmt.format(start), end: fmt.format(end));
  }

  @override
  Widget build(BuildContext context) {
    final isPro = ref.watch(userSettingsProvider).isPro;

    if (!isPro) return _ProGate(onViewPro: () => context.push('/settings/subscription'));

    final logsAsync = ref.watch(logsForRangeProvider(_range));
    final streak = ref.watch(streakProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(context),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PeriodSelector(
              selected: _days,
              onSelect: (d) => setState(() => _days = d),
            ),
            Expanded(
              child: logsAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.accent,
                    strokeWidth: 2,
                  ),
                ),
                error: (_, __) => Center(
                  child: Text(
                    'Failed to load data.',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ),
                data: (logs) => logs.isEmpty
                    ? _EmptyState(days: _days)
                    : _InsightsBody(
                        logs: logs,
                        streak: streak,
                        days: _days,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context) => AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: Row(
          children: [
            Text(
              'Insights',
              style: AppTextStyles.labelLarge
                  .copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(width: 8),
            _ProBadge(),
          ],
        ),
      );
}

// ── Pro gate ──────────────────────────────────────────────────────────────────

class _ProGate extends StatelessWidget {
  final VoidCallback onViewPro;
  const _ProGate({required this.onViewPro});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Row(
            children: [
              Text(
                'Insights',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(width: 8),
              _ProBadge(),
            ],
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 40),
                Text('Unlock Insights', style: AppTextStyles.headingLarge),
                const SizedBox(height: 12),
                Text(
                  'See patterns in your daily score, best day of the week, top routines, and more.',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 32),
                AppButton(
                  label: 'View Pro',
                  fullWidth: true,
                  onPressed: onViewPro,
                ),
              ],
            ),
          ),
        ),
      );
}

// ── Period selector ───────────────────────────────────────────────────────────

class _PeriodSelector extends StatelessWidget {
  final int selected;
  final void Function(int) onSelect;

  const _PeriodSelector({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Row(
        children: [7, 30, 90].map((d) {
          final isActive = selected == d;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => onSelect(d),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color:
                      isActive ? AppColors.accent : AppColors.surface,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: isActive ? AppColors.accent : AppColors.border,
                  ),
                ),
                child: Text(
                  '${d}d',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: isActive
                        ? AppColors.background
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final int days;
  const _EmptyState({required this.days});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.insights_rounded,
                  size: 40, color: AppColors.textMuted),
              const SizedBox(height: 16),
              Text(
                'No data for the last $days days',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              Text(
                'Complete tasks and log routines to\nbuild your insights.',
                textAlign: TextAlign.center,
                style:
                    AppTextStyles.bodySmall.copyWith(color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      );
}

// ── Body ──────────────────────────────────────────────────────────────────────

class _InsightsBody extends StatelessWidget {
  final List<DailyLog> logs;
  final StreakData streak;
  final int days;

  const _InsightsBody({
    required this.logs,
    required this.streak,
    required this.days,
  });

  @override
  Widget build(BuildContext context) {
    final avgScore =
        (logs.fold(0, (s, l) => s + l.score) / logs.length).round();
    final bestDay = _bestDayOfWeek();
    final dayAvgs = _dayOfWeekAverages();
    final scoreBars = _buildScoreBars();
    final topRoutines = _topRoutines();
    final streakDaysInPeriod = logs.where((l) => l.streakDay).length;
    final totalTasks = logs.fold(0, (s, l) => s + l.tasks.length);
    final doneTasks = logs.fold(0, (s, l) => s + l.tasksCompleted);
    final completionRate = totalTasks > 0 ? doneTasks / totalTasks : 0.0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
      children: [
        // ── Callout ───────────────────────────────────────────────────
        if (bestDay != null)
          _HighlightCallout(
            dayName: _dayName(bestDay.key),
            avgScore: bestDay.value.round(),
            overallAvg: avgScore,
            activeDays: logs.length,
          ),
        const SizedBox(height: 20),

        // ── Score trend ───────────────────────────────────────────────
        const _SectionLabel(label: 'Score trend'),
        const SizedBox(height: 4),
        Text(
          '${days}d average · $avgScore pts',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: 12),
        AppCard(child: _ScoreTrendChart(bars: scoreBars)),
        const SizedBox(height: 20),

        // ── Day of week ───────────────────────────────────────────────
        const _SectionLabel(label: 'By day of week'),
        const SizedBox(height: 12),
        AppCard(
          child: _DayOfWeekChart(
            dayAvgs: dayAvgs,
            bestDow: bestDay?.key,
          ),
        ),
        const SizedBox(height: 20),

        // ── Task completion ───────────────────────────────────────────
        const _SectionLabel(label: 'Task completion'),
        const SizedBox(height: 12),
        AppCard(
          child: _CompletionSection(
            rate: completionRate,
            done: doneTasks,
            total: totalTasks,
          ),
        ),
        const SizedBox(height: 20),

        // ── Top routines ──────────────────────────────────────────────
        if (topRoutines.isNotEmpty) ...[
          const _SectionLabel(label: 'Top routines'),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              children: topRoutines.asMap().entries.map((entry) {
                final r = entry.value;
                final isLast = entry.key == topRoutines.length - 1;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 16,
                            child: Text(
                              '${entry.key + 1}',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.textMuted,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              r.name,
                              style: AppTextStyles.bodyMedium,
                            ),
                          ),
                          Text(
                            '${r.sessions} ${r.sessions == 1 ? 'session' : 'sessions'}',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                    if (!isLast)
                      const Divider(
                          color: AppColors.border, height: 1, thickness: 1),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),
        ],

        // ── Streak ────────────────────────────────────────────────────
        const _SectionLabel(label: 'Streak'),
        const SizedBox(height: 12),
        _StreakGrid(
          current: streak.current,
          longest: streak.longest,
          inPeriod: streakDaysInPeriod,
        ),
      ],
    );
  }

  MapEntry<int, double>? _bestDayOfWeek() {
    final Map<int, List<int>> byDow = {};
    for (final log in logs) {
      final dow = DateTime.parse(log.date).weekday;
      byDow[dow] = [...(byDow[dow] ?? []), log.score];
    }
    if (byDow.isEmpty) return null;
    return byDow.entries
        .map((e) => MapEntry(
            e.key, e.value.fold(0, (a, b) => a + b) / e.value.length))
        .reduce((a, b) => a.value > b.value ? a : b);
  }

  Map<int, double> _dayOfWeekAverages() {
    final Map<int, List<int>> byDow = {};
    for (final log in logs) {
      final dow = DateTime.parse(log.date).weekday;
      byDow[dow] = [...(byDow[dow] ?? []), log.score];
    }
    return {
      for (final e in byDow.entries)
        e.key: e.value.fold(0, (a, b) => a + b) / e.value.length,
    };
  }

  List<({String name, int sessions})> _topRoutines() {
    final Map<String, int> counts = {};
    for (final log in logs) {
      for (final r in log.routines) {
        if (r.sessions.isNotEmpty) {
          counts[r.name] = (counts[r.name] ?? 0) + r.sessions.length;
        }
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(5).map((e) => (name: e.key, sessions: e.value)).toList();
  }

  List<({String label, double score, bool isEmpty})> _buildScoreBars() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = today.subtract(Duration(days: days - 1));
    final fmt = DateFormat('yyyy-MM-dd');

    if (days == 7) {
      const dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
      final result = <({String label, double score, bool isEmpty})>[];
      for (int i = 0; i < 7; i++) {
        final date = start.add(Duration(days: i));
        final dateStr = fmt.format(date);
        DailyLog? log;
        for (final l in logs) {
          if (l.date == dateStr) {
            log = l;
            break;
          }
        }
        result.add((
          label: dayLabels[date.weekday - 1],
          score: log?.score.toDouble() ?? 0.0,
          isEmpty: log == null,
        ));
      }
      return result;
    }

    final groupSize = days <= 30 ? 7 : 14;
    final numBars = (days / groupSize).ceil();
    final result = <({String label, double score, bool isEmpty})>[];
    for (int i = 0; i < numBars; i++) {
      final groupStart = start.add(Duration(days: i * groupSize));
      final groupEnd = groupStart.add(Duration(days: groupSize - 1));
      final groupLogs = logs.where((l) {
        final d = DateTime.parse(l.date);
        return !d.isBefore(groupStart) && !d.isAfter(groupEnd);
      }).toList();
      if (groupLogs.isEmpty) {
        result.add((label: 'W${i + 1}', score: 0.0, isEmpty: true));
      } else {
        final avg =
            groupLogs.fold(0, (s, l) => s + l.score) / groupLogs.length;
        result.add((label: 'W${i + 1}', score: avg, isEmpty: false));
      }
    }
    return result;
  }

  String _dayName(int weekday) {
    const names = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];
    return names[(weekday - 1).clamp(0, 6)];
  }
}

// ── Highlight callout ─────────────────────────────────────────────────────────

class _HighlightCallout extends StatelessWidget {
  final String dayName;
  final int avgScore;
  final int overallAvg;
  final int activeDays;

  const _HighlightCallout({
    required this.dayName,
    required this.avgScore,
    required this.overallAvg,
    required this.activeDays,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.accent.withValues(alpha: 0.08),
          border: Border.all(
              color: AppColors.accent.withValues(alpha: 0.25)),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            const Icon(Icons.insights_rounded,
                size: 16, color: AppColors.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Best day: $dayName — avg $avgScore pts',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.accent),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$activeDays active days · overall avg $overallAvg pts',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

// ── Score trend chart ─────────────────────────────────────────────────────────

class _ScoreTrendChart extends StatelessWidget {
  final List<({String label, double score, bool isEmpty})> bars;

  const _ScoreTrendChart({required this.bars});

  @override
  Widget build(BuildContext context) {
    final maxScore =
        bars.fold(0.0, (m, b) => b.score > m ? b.score : m);

    return SizedBox(
      height: 120,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: bars.map((bar) {
          const maxBarH = 72.0;
          final fraction = maxScore > 0 ? bar.score / maxScore : 0.0;
          final barH = bar.isEmpty
              ? 2.0
              : (fraction * maxBarH).clamp(4.0, maxBarH);

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (!bar.isEmpty)
                    Text(
                      '${bar.score.round()}',
                      style: AppTextStyles.caption
                          .copyWith(fontSize: 9, color: AppColors.textMuted),
                    )
                  else
                    const SizedBox(height: 13),
                  const SizedBox(height: 2),
                  Container(
                    height: barH,
                    decoration: BoxDecoration(
                      color: bar.isEmpty
                          ? AppColors.border
                          : AppColors.accent.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    bar.label,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 9,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── Day of week chart ─────────────────────────────────────────────────────────

class _DayOfWeekChart extends StatelessWidget {
  final Map<int, double> dayAvgs;
  final int? bestDow;

  const _DayOfWeekChart({required this.dayAvgs, this.bestDow});

  @override
  Widget build(BuildContext context) {
    const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final maxVal =
        dayAvgs.values.fold(0.0, (m, v) => v > m ? v : m);

    return Column(
      children: List.generate(7, (i) {
        final dow = i + 1;
        final avg = dayAvgs[dow];
        final isBest = dow == bestDow;
        final fraction =
            avg != null && maxVal > 0 ? (avg / maxVal).clamp(0.0, 1.0) : 0.0;

        return Padding(
          padding: EdgeInsets.only(bottom: i < 6 ? 10 : 0),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  dayNames[i],
                  style: AppTextStyles.caption.copyWith(
                    color: isBest
                        ? AppColors.accent
                        : AppColors.textMuted,
                    fontWeight:
                        isBest ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 6,
                    backgroundColor: AppColors.border,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isBest
                          ? AppColors.accent
                          : AppColors.accent.withValues(alpha: 0.4),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 24,
                child: Text(
                  avg != null ? '${avg.round()}' : '—',
                  style: AppTextStyles.caption.copyWith(
                    color: isBest
                        ? AppColors.accent
                        : AppColors.textMuted,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

// ── Completion section ────────────────────────────────────────────────────────

class _CompletionSection extends StatelessWidget {
  final double rate;
  final int done;
  final int total;

  const _CompletionSection({
    required this.rate,
    required this.done,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (rate * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Tasks completed', style: AppTextStyles.bodyMedium),
            Text(
              '$pct%',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.accent),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: rate.clamp(0.0, 1.0),
            minHeight: 4,
            backgroundColor: AppColors.border,
            valueColor:
                const AlwaysStoppedAnimation<Color>(AppColors.accent),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '$done of $total tasks across active days',
          style: AppTextStyles.caption,
        ),
      ],
    );
  }
}

// ── Streak grid ───────────────────────────────────────────────────────────────

class _StreakGrid extends StatelessWidget {
  final int current;
  final int longest;
  final int inPeriod;

  const _StreakGrid({
    required this.current,
    required this.longest,
    required this.inPeriod,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(4),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _StreakCell(label: 'Current streak', value: '$current'),
            const VerticalDivider(
                color: AppColors.border, width: 1, thickness: 1),
            _StreakCell(label: 'Longest streak', value: '$longest'),
            const VerticalDivider(
                color: AppColors.border, width: 1, thickness: 1),
            _StreakCell(label: 'This period', value: '$inPeriod'),
          ],
        ),
      ),
    );
  }
}

class _StreakCell extends StatelessWidget {
  final String label;
  final String value;

  const _StreakCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                value,
                style: AppTextStyles.headingMedium
                    .copyWith(color: AppColors.accent),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: AppTextStyles.caption,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
}

// ── Shared helpers ────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) => Text(
        label,
        style: AppTextStyles.labelMedium
            .copyWith(color: AppColors.textSecondary),
      );
}

class _ProBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.accent.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
          border:
              Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
        ),
        child: Text(
          'PRO',
          style: AppTextStyles.labelSmall.copyWith(
            color: AppColors.accent,
            fontSize: 9,
            letterSpacing: 1,
          ),
        ),
      );
}
