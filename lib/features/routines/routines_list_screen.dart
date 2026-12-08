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

                        // Day-strip visual
                        if (routines.isNotEmpty)
                          _DayStrip(routines: routines)
                              .animate()
                              .fadeIn(duration: 220.ms, delay: 60.ms),

                        if (routines.isNotEmpty) const SizedBox(height: 24),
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
                        final routine = routines[index];
                        return Padding(
                          padding:
                              const EdgeInsets.fromLTRB(20, 0, 20, 10),
                          child: _RoutineListCard(routine: routine),
                        )
                            .animate()
                            .fadeIn(
                              duration: 200.ms,
                              delay: (60 + index * 30).ms,
                            )
                            .slideY(begin: 0.04, end: 0);
                      },
                      childCount: routines.length,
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

// ── Day Strip ────────────────────────────────────────────────────────────────

class _DayStrip extends StatelessWidget {
  final List<RoutineModel> routines;

  const _DayStrip({required this.routines});

  @override
  Widget build(BuildContext context) {
    final totalMinutes =
        routines.fold<int>(0, (sum, r) => sum + r.totalMinutes);
    if (totalMinutes == 0) return const SizedBox.shrink();

    return SizedBox(
      height: 36,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(routines.length, (i) {
            final routine = routines[i];
            final fraction = routine.totalMinutes / totalMinutes;
            final width = (fraction * 280).clamp(32.0, 200.0);
            final opacity = 0.4 + (0.5 * (1 - i / routines.length));

            return Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Tooltip(
                message: routine.name,
                child: Container(
                  width: width,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: opacity),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    routine.name,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.textPrimary,
                      fontSize: 10,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

// ── Routine List Card ────────────────────────────────────────────────────────

class _RoutineListCard extends StatelessWidget {
  final RoutineModel routine;

  const _RoutineListCard({required this.routine});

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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(routine.name,
                      style: AppTextStyles.bodyLarge
                          .copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        routine.durationLabel,
                        style: AppTextStyles.bodySmall,
                      ),
                      if (routine.plannedTimeLabel != null) ...[
                        Text('  ·  ', style: AppTextStyles.bodySmall),
                        Text(
                          routine.plannedTimeLabel!,
                          style: AppTextStyles.bodySmall,
                        ),
                      ],
                    ],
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
