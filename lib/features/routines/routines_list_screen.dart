import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/routine_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/scaffold_with_nav.dart';

class RoutinesListScreen extends ConsumerWidget {
  const RoutinesListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider);

    // Colours follow creation order, so a routine keeps its colour when
    // its times change. The list itself reads in time-of-day order.
    final byCreated = [...routines]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final colors = {
      for (var i = 0; i < byCreated.length; i++)
        byCreated[i].id: AppColors.routineColor(i),
    };
    final ordered = [...byCreated]..sort(_byPlannedStart);

    return ScaffoldWithNav(
      showNav: true,
      child: SafeArea(
        child: Stack(
          children: [
            CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header
                        Text(
                          'Routines',
                          style: AppTextStyles.headingLarge,
                        ).animate().fadeIn(duration: 200.ms),

                        const SizedBox(height: 6),

                        Text(
                          'This is how you want your day to be structured.',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ).animate().fadeIn(duration: 200.ms, delay: 30.ms),

                        const SizedBox(height: 24),

                        // 24-hour day track
                        if (routines.any((r) => r.plannedStart != null))
                          _DayTrack(routines: ordered, colors: colors)
                              .animate()
                              .fadeIn(duration: 220.ms, delay: 60.ms),

                        if (routines.any((r) => r.plannedStart != null))
                          const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),

                if (routines.isEmpty)
                  SliverFillRemaining(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.view_timeline_outlined,
                            size: 48,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No routines yet',
                            style: AppTextStyles.headingSmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Build the structure of your ideal day.',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 28),
                          AppButton(
                            label: 'Add routine',
                            onPressed: () =>
                                context.push('/routines/create'),
                          ),
                        ],
                      ).animate().fadeIn(duration: 220.ms),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final routine = ordered[index];
                        return Padding(
                          padding:
                              const EdgeInsets.fromLTRB(20, 0, 20, 10),
                          child: _RoutineListCard(
                            routine: routine,
                            color: colors[routine.id]!,
                          ),
                        )
                            .animate()
                            .fadeIn(
                              duration: 200.ms,
                              delay: (60 + index * 30).ms,
                            )
                            .slideY(begin: 0.04, end: 0);
                      },
                      childCount: ordered.length,
                    ),
                  ),

                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),

            // FAB
            Positioned(
              bottom: 16,
              right: 20,
              child: FloatingActionButton(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.onAccent,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                onPressed: () => context.push('/routines/create'),
                child: const Icon(Icons.add_rounded),
              ).animate().fadeIn(duration: 250.ms, delay: 100.ms),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Day Track ────────────────────────────────────────────────────────────────

/// Routines without a planned time go after the timed ones.
int _byPlannedStart(RoutineModel a, RoutineModel b) {
  final sa = a.plannedStart, sb = b.plannedStart;
  if (sa == null && sb == null) return 0;
  if (sa == null) return 1;
  if (sb == null) return -1;
  return _minutes(sa).compareTo(_minutes(sb));
}

int _minutes(TimeOfDayModel t) => t.hour * 60 + t.minute;

class _Segment {
  final RoutineModel routine;
  final int start; // minutes from midnight
  final int end;
  int lane = 0;

  _Segment(this.routine, this.start, this.end);
}

/// The planned windows on a 00–24 bar, each routine at its real time.
/// Overlapping windows drop to a second row. Tapping a block names it.
class _DayTrack extends StatefulWidget {
  final List<RoutineModel> routines; // in time order
  final Map<String, Color> colors;

  const _DayTrack({required this.routines, required this.colors});

  @override
  State<_DayTrack> createState() => _DayTrackState();
}

class _DayTrackState extends State<_DayTrack> {
  static const double _blockH = 14;
  static const double _laneH = 17;
  static const double _pad = 5;

  String? _selectedId;

  List<_Segment> _segments() {
    final segs = <_Segment>[];
    for (final r in widget.routines) {
      if (r.plannedStart == null || r.plannedEnd == null) continue;
      final s = _minutes(r.plannedStart!);
      final e = _minutes(r.plannedEnd!);
      if (e > s) {
        segs.add(_Segment(r, s, e));
      } else if (e < s) {
        // Crosses midnight (sleep): draw both ends of the night.
        segs.add(_Segment(r, s, 1440));
        if (e > 0) segs.add(_Segment(r, 0, e));
      }
    }
    segs.sort((a, b) => a.start.compareTo(b.start));
    final laneEnds = <int>[];
    for (final seg in segs) {
      var lane = laneEnds.indexWhere((end) => end <= seg.start);
      if (lane == -1) {
        lane = laneEnds.length;
        laneEnds.add(0);
      }
      laneEnds[lane] = seg.end;
      seg.lane = lane;
    }
    return segs;
  }

  @override
  Widget build(BuildContext context) {
    final segs = _segments();
    if (segs.isEmpty) return const SizedBox.shrink();
    final lanes = segs.fold<int>(0, (m, s) => s.lane + 1 > m ? s.lane + 1 : m);
    final trackH = _pad * 2 + lanes * _laneH - (_laneH - _blockH);

    final now = TimeOfDay.now();
    final nowMin = now.hour * 60 + now.minute;

    final selected =
        widget.routines.where((r) => r.id == _selectedId).firstOrNull;
    final timedToday = widget.routines
        .where((r) => r.plannedStart != null && r.isActiveToday())
        .toList();
    final next = timedToday
            .where((r) => _minutes(r.plannedStart!) > nowMin)
            .firstOrNull ??
        timedToday.firstOrNull;

    // One line, read left to right: "Next: Workout at 18:30".
    final RoutineModel? focus = selected ?? next;
    final Color? focusColor = focus == null ? null : widget.colors[focus.id];
    final String prefix;
    final String suffix;
    if (selected != null) {
      prefix = '';
      suffix = '  ·  ${selected.plannedTimeLabel ?? selected.durationLabel}';
    } else if (next != null) {
      prefix = 'Next: ';
      suffix = ' at ${next.plannedStart!.format()}';
    } else {
      prefix = 'Nothing planned today';
      suffix = '';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              children: [
                if (focusColor != null) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: focusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textMuted),
                      children: [
                        TextSpan(text: prefix),
                        if (focus != null)
                          TextSpan(
                            text: focus.name,
                            style: TextStyle(
                              color: focusColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        TextSpan(
                          text: suffix,
                          style: const TextStyle(
                              color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, constraints) {
            final w = constraints.maxWidth;
            double x(int min) => w * min / 1440;
            return SizedBox(
              height: trackH,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.background.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  for (final h in const [6, 12, 18])
                    Positioned(
                      left: x(h * 60),
                      top: 0,
                      bottom: 0,
                      child: Container(width: 1, color: AppColors.borderSubtle),
                    ),
                  for (final seg in segs)
                    Positioned(
                      left: x(seg.start),
                      top: _pad + seg.lane * _laneH,
                      width: (x(seg.end) - x(seg.start)).clamp(5.0, w),
                      height: _blockH,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _selectedId =
                            _selectedId == seg.routine.id
                                ? null
                                : seg.routine.id),
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 160),
                          opacity: _selectedId == null ||
                                  _selectedId == seg.routine.id
                              ? 1
                              : 0.22,
                          child: Container(
                            decoration: BoxDecoration(
                              color: widget.colors[seg.routine.id],
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: x(nowMin) - 1,
                    top: -4,
                    bottom: -4,
                    child: Container(
                      width: 2,
                      decoration: BoxDecoration(
                        color: AppColors.textPrimary,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final h in const ['00', '06', '12', '18', '24'])
                Text(
                  h,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.textDisabled,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Routine List Card ────────────────────────────────────────────────────────

class _RoutineListCard extends StatelessWidget {
  final RoutineModel routine;
  final Color color;

  const _RoutineListCard({required this.routine, required this.color});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/routines/${routine.id}'),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(routine.name,
                      style: AppTextStyles.bodyLarge
                          .copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(
                    routine.plannedTimeLabel != null
                        ? '${routine.plannedTimeLabel}  ·  ${routine.durationLabel}'
                        : routine.durationLabel,
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
