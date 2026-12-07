import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/recovery_task_model.dart';
import '../../core/models/repeat_template_model.dart';
import '../../core/models/routine_model.dart';
import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/daily_reset_service.dart';
import '../../core/services/hive_service.dart';
import '../../core/services/home_widget_service.dart';
import '../../core/services/last_visit_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/purchase_service.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/scaffold_with_nav.dart';

class TodayViewScreen extends ConsumerStatefulWidget {
  const TodayViewScreen({super.key});

  @override
  ConsumerState<TodayViewScreen> createState() => _TodayViewScreenState();
}

class _TodayViewScreenState extends ConsumerState<TodayViewScreen> {
  bool _upcomingExpanded = false;
  bool _resetChecked = false;
  bool _suggestionsExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkReset());
    // Handle "Open Task" action tapped while app is in foreground
    NotificationService.onOpenTask = (taskId) {
      if (mounted) context.push('/tasks/$taskId');
    };
  }

  @override
  void dispose() {
    NotificationService.onOpenTask = null;
    HomeWidgetLinks.detach(_openFromWidget);
    super.dispose();
  }

  /// Opens the screen a home screen widget tap points at (momentum://…).
  void _openFromWidget(Uri uri) {
    if (!mounted) return;
    final id = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
    switch (uri.host) {
      case 'add':
        context.push('/tasks/create');
      case 'task':
        if (id != null) context.push('/tasks/$id');
      case 'routine':
        // Expanding the card opens its log form when not yet logged today.
        context.go('/home');
        if (id != null) {
          ref.read(expandedRoutineIdProvider.notifier).state = id;
        }
      case 'carried':
        context.push(id != null ? '/recovery/$id' : '/recovery');
      case 'recovery':
        context.push('/recovery');
      default:
        context.go('/home');
    }
  }

  // Silently request POST_NOTIFICATIONS on Android 13+. This is a runtime
  // permission that onboarding may have missed on OS upgrades or reinstalls.
  // Exact alarm fallback is handled per-notification in NotificationService.
  Future<void> _ensureNotificationPermissions() async {
    final settings = ref.read(userSettingsProvider);
    if (!settings.notificationsEnabled) return;
    await NotificationService.instance.requestPermission();
  }

  Future<void> _checkReset() async {
    if (_resetChecked) return;

    final uid = ref.read(currentUserProvider).value?.uid
        ?? FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;

    // Only mark as done once we have a valid uid, so a null-uid early return
    // does not permanently block this from running in the same session.
    _resetChecked = true;

    try {
      PurchaseService.instance.init(uid);
      await _ensureNotificationPermissions();

      // First open or reinstall: Hive is empty → pull everything from Firestore
      if (HiveService.instance.isEmpty) {
        await SyncService.instance.pull(uid);
        ref.invalidate(tasksProvider);
        ref.invalidate(routinesProvider);
        ref.invalidate(streakProvider);
        ref.invalidate(userSettingsProvider);
        ref.invalidate(dailyLogsProvider);
        ref.invalidate(recoveryTasksProvider);
        ref.invalidate(repeatTemplatesProvider);
      } else {
        // Auto-sync: push to Firestore if more than 12 h since last sync
        SyncService.instance.autoSyncIfNeeded(uid);
      }

      final prefs = ref.read(sharedPreferencesProvider);
      final settings = ref.read(userSettingsProvider);
      // Previous visit day, for "N days since your last visit" on the check-in.
      final lastVisit = await LastVisitService.recordVisit(prefs);

      final hadPending = await DailyResetService.instance.runIfNeeded(
        prefs: prefs,
        settings: settings,
      );

      if (hadPending) {
        // Hive was modified by the reset — reload providers from updated data
        ref.invalidate(tasksProvider);
        ref.invalidate(routinesProvider);
        ref.invalidate(dailyLogsProvider);
        ref.invalidate(recoveryTasksProvider);
        // The reset can pause or break the streak too.
        ref.invalidate(streakProvider);
      }

      // Read providers after reset has finished so their state is up-to-date
      final routines = ref.read(routinesProvider);
      final carriedTasks = ref.read(carriedOverTasksProvider);
      final activeRecovery = ref.read(activeRecoveryTasksProvider);
      await NotificationService.instance.scheduleOnAppOpen(
        settings: settings,
        routines: routines,
        carriedTasks: carriedTasks,
      );

      // First open of a new day: show the morning check-in (yesterday or the
      // time away, carried-over tasks, recovery). Skipped for a brand-new
      // user with nothing to look back on.
      final hasHistory = ref.read(dailyLogsProvider).isNotEmpty;
      if (hadPending &&
          (hasHistory || carriedTasks.isNotEmpty || activeRecovery.isNotEmpty) &&
          mounted) {
        final last = lastVisit == null
            ? ''
            : '&last=${DateFormat('yyyy-MM-dd').format(lastVisit)}';
        context.push(
            '/checkin?days=${LastVisitService.daysSince(lastVisit)}$last');
      }

      // Handle "Open Task" tapped while app was killed (background isolate wrote
      // the task ID to SharedPreferences; navigate now that the app is running).
      final pendingTaskId = prefs.getString('pending_open_task');
      if (pendingTaskId != null) {
        await prefs.remove('pending_open_task');
        if (mounted) context.push('/tasks/$pendingTaskId');
      }

      // Show suggestion bottom sheet if there are pending suggestions for today
      final suggestions = ref.read(pendingSuggestionsProvider);
      if (suggestions.isNotEmpty && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showSuggestionsSheet();
        });
      }
    } catch (e, stack) {
      debugPrint('_checkReset failed: $e\n$stack');
    }

    // Startup is done — act on a pending home screen widget tap (and any
    // later ones while the app is open).
    if (mounted) HomeWidgetLinks.attach(_openFromWidget);
  }

  // ── Suggestion helpers ────────────────────────────────────────────────────

  Future<void> _acceptSuggestion(RepeatTemplate template) async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final now = DateTime.now();

    // Same name already on today's list → don't add a second copy. Record the
    // suggestion as accepted so it stops being offered today.
    if (hasDuplicateTodayTask(ref.read(todayTasksProvider), template.title)) {
      await HiveService.instance
          .saveSuggestionDecision(today, template.id, 'accepted');
      ref.read(todaySuggestionStateProvider.notifier).update(
          (s) => {...s, template.id: 'accepted'});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.surface,
            content: Text('"${template.title}" already exists for today',
                style: AppTextStyles.bodyMedium),
          ),
        );
      }
      return;
    }

    DateTime? reminderAt;
    if (template.reminderHour != null) {
      final candidate = DateTime(now.year, now.month, now.day,
          template.reminderHour!, template.reminderMinute ?? 0);
      if (candidate.isAfter(now)) reminderAt = candidate;
    }

    final task = TaskModel(
      id: newId(),
      title: template.title,
      notes: template.notes,
      effort: template.effort,
      status: TaskStatus.pending,
      addedToday: true,
      createdAt: now,
      reminderAt: reminderAt,
    );

    await ref.read(tasksProvider.notifier).addTask(task);
    if (reminderAt != null) {
      await NotificationService.instance
          .scheduleTaskReminder(task, ref.read(userSettingsProvider));
    }

    await HiveService.instance
        .saveSuggestionDecision(today, template.id, 'accepted');
    ref.read(todaySuggestionStateProvider.notifier).update(
        (s) => {...s, template.id: 'accepted'});

    final updated = template.copyWith(consecutiveSkips: 0);
    await ref.read(repeatTemplatesProvider.notifier).updateTemplate(updated);
  }

  Future<void> _skipSuggestion(RepeatTemplate template) async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final newSkips = template.consecutiveSkips + 1;

    await HiveService.instance
        .saveSuggestionDecision(today, template.id, 'skipped');
    ref.read(todaySuggestionStateProvider.notifier).update(
        (s) => {...s, template.id: 'skipped'});

    final updated = template.copyWith(consecutiveSkips: newSkips);
    await ref.read(repeatTemplatesProvider.notifier).updateTemplate(updated);

    if (newSkips >= 5 && mounted) {
      _showPausePrompt(template);
    }
  }

  void _showPausePrompt(RepeatTemplate template) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: AppColors.border),
        ),
        title: Text('Pause suggestions?', style: AppTextStyles.headingSmall),
        content: Text(
          '"${template.title}" has been skipped 5 times in a row. Pause its suggestions?',
          style: AppTextStyles.bodyMedium
              .copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
            child: Text('Keep suggesting',
                style:
                    AppTextStyles.labelLarge.copyWith(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context, rootNavigator: true).pop();
              final paused = template.copyWith(isPaused: true);
              await ref
                  .read(repeatTemplatesProvider.notifier)
                  .updateTemplate(paused);
            },
            child: Text('Pause',
                style:
                    AppTextStyles.labelLarge.copyWith(color: AppColors.accent)),
          ),
        ],
      ),
    );
  }

  void _showSuggestionsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (_) => _SuggestionsSheet(
        onAccept: _acceptSuggestion,
        onSkip: _skipSuggestion,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(todayTasksProvider);
    final upcomingTasks = ref.watch(upcomingTasksProvider);
    final carriedTasks = ref.watch(carriedOverTasksProvider);
    final recoveryTasks = ref.watch(activeRecoveryTasksProvider);
    final visibleRecoveryTasks = ref.watch(visibleRecoveryTasksProvider);
    final routines = ref.watch(todayRoutinesProvider);
    final score = ref.watch(scoreProvider);
    final streak = ref.watch(streakProvider);
    final pendingSuggestions = ref.watch(pendingSuggestionsProvider);
    final isEmpty = tasks.isEmpty &&
        routines.isEmpty &&
        carriedTasks.isEmpty &&
        recoveryTasks.isEmpty;

    return ScaffoldWithNav(
      showNav: false,
      child: SafeArea(
        child: RefreshIndicator(
          color: AppColors.accent,
          backgroundColor: AppColors.surface,
          onRefresh: () async {
            await Future.delayed(const Duration(milliseconds: 300));
          },
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text('Today', style: AppTextStyles.headingLarge),
                          Text(
                            DateFormat('EEE, d MMM').format(DateTime.now()),
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ).animate().fadeIn(duration: 200.ms),

                      const SizedBox(height: 16),

                      // Score + Streak chips
                      Row(
                        children: [
                          _ScoreChip(
                            label: '${score.today} / ${score.total}',
                            onTap: () => context.push('/scores'),
                          ),
                          const SizedBox(width: 10),
                          _StreakChip(
                            days: streak.current,
                            onTap: () => context.push('/streaks'),
                          ),
                        ],
                      ).animate().fadeIn(duration: 220.ms, delay: 40.ms),

                      // ── Suggestions collapsible ──────────────────────────
                      if (pendingSuggestions.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        GestureDetector(
                          onTap: () => setState(() =>
                              _suggestionsExpanded = !_suggestionsExpanded),
                          child: Row(
                            children: [
                              Text('Suggested for today',
                                  style: AppTextStyles.labelMedium.copyWith(
                                      color: AppColors.textSecondary)),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.accent.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '${pendingSuggestions.length}',
                                  style: AppTextStyles.labelSmall
                                      .copyWith(color: AppColors.accent),
                                ),
                              ),
                              const Spacer(),
                              AnimatedRotation(
                                turns: _suggestionsExpanded ? 0.5 : 0,
                                duration: const Duration(milliseconds: 200),
                                child: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_suggestionsExpanded) ...[
                          const SizedBox(height: 8),
                          ...pendingSuggestions.map((t) => Padding(
                                padding:
                                    const EdgeInsets.only(bottom: 8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                        color: AppColors.border),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(t.title,
                                                style:
                                                    AppTextStyles.bodyLarge),
                                            const SizedBox(height: 2),
                                            Text(t.scheduleLabel,
                                                style: AppTextStyles.caption
                                                    .copyWith(
                                                        color: AppColors
                                                            .textMuted)),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      TextButton(
                                        onPressed: () => _skipSuggestion(t),
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 6),
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize
                                              .shrinkWrap,
                                        ),
                                        child: Text('Skip',
                                            style: AppTextStyles.labelSmall
                                                .copyWith(
                                                    color:
                                                        AppColors.textMuted)),
                                      ),
                                      const SizedBox(width: 4),
                                      ElevatedButton(
                                        onPressed: () =>
                                            _acceptSuggestion(t),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.accent,
                                          foregroundColor:
                                              AppColors.background,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 7),
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize
                                              .shrinkWrap,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                        ),
                                        child: Text('Add',
                                            style: AppTextStyles.labelSmall
                                                .copyWith(
                                                    color: Colors.white,
                                                    fontWeight:
                                                        FontWeight.w600)),
                                      ),
                                    ],
                                  ),
                                ),
                              )),
                        ],
                      ],

                      const SizedBox(height: 28),
                    ],
                  ),
                ),
              ),

              if (isEmpty) ...[
                // ── Empty state ──────────────────────────────────────────────
                SliverToBoxAdapter(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: MediaQuery.of(context).size.height * 0.5,
                    ),
                    child: _EmptyTodayState(
                      onAddTask: () => context.push('/tasks/create'),
                      onAddRoutine: () => context.push('/routines/create'),
                    ),
                  ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.04, end: 0),
                ),
                // ── Upcoming tasks still visible when scrolling ──────────────
                if (upcomingTasks.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: GestureDetector(
                        onTap: () => setState(
                            () => _upcomingExpanded = !_upcomingExpanded),
                        child: Row(
                          children: [
                            Text('Upcoming tasks',
                                style: AppTextStyles.labelMedium.copyWith(
                                    color: AppColors.textSecondary)),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                '${upcomingTasks.length}',
                                style: AppTextStyles.labelSmall.copyWith(
                                    color: AppColors.textSecondary),
                              ),
                            ),
                            const Spacer(),
                            AnimatedRotation(
                              turns: _upcomingExpanded ? 0.5 : 0,
                              duration: const Duration(milliseconds: 200),
                              child: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ).animate().fadeIn(duration: 200.ms),
                  ),
                  if (_upcomingExpanded)
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final task = upcomingTasks[index];
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                            child: _UpcomingTaskRow(task: task),
                          )
                              .animate()
                              .fadeIn(
                                  duration: 180.ms, delay: (index * 25).ms)
                              .slideY(begin: 0.03, end: 0);
                        },
                        childCount: upcomingTasks.length,
                      ),
                    ),
                ],
              ] else ...[
                // ── Tasks Section ────────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _SectionHeader(
                      title: 'Tasks',
                      count: tasks.length,
                      onAdd: () => context.push('/tasks/create'),
                    ),
                  ).animate().fadeIn(duration: 220.ms, delay: 60.ms),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 10)),

                if (tasks.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 32),
                      child: Center(
                        child: Text(
                          'No tasks for today',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ).animate().fadeIn(duration: 200.ms),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final task = tasks[index];
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                          child: _TaskRow(task: task),
                        )
                            .animate()
                            .fadeIn(
                                duration: 200.ms,
                                delay: (60 + index * 30).ms)
                            .slideY(begin: 0.04, end: 0);
                      },
                      childCount: tasks.length,
                    ),
                  ),

                // ── Carried-over tasks banner ────────────────────────────────
                if (carriedTasks.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: SizedBox(height: 8)),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: GestureDetector(
                        onTap: () => context.push('/recovery'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 11),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                                color:
                                    AppColors.warning.withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.restore_rounded,
                                  size: 16, color: AppColors.warning),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${carriedTasks.length} pending task${carriedTasks.length == 1 ? '' : 's'}',
                                  style: AppTextStyles.bodySmall
                                      .copyWith(color: AppColors.warning),
                                ),
                              ),
                              Text(
                                'Recover',
                                style: AppTextStyles.labelSmall
                                    .copyWith(color: AppColors.warning),
                              ),
                              const SizedBox(width: 2),
                              const Icon(Icons.chevron_right_rounded,
                                  size: 16, color: AppColors.warning),
                            ],
                          ),
                        ),
                      ),
                    ).animate().fadeIn(duration: 200.ms),
                  ),
                ],

                // ── Recovery Tasks Section ───────────────────────────────────
                if (visibleRecoveryTasks.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: SizedBox(height: 20)),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          Text('Recovery tasks',
                              style: AppTextStyles.headingSmall),
                          const SizedBox(width: 8),
                          // Badge shows only pending count
                          if (recoveryTasks.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                '${recoveryTasks.length}',
                                style: AppTextStyles.labelSmall.copyWith(
                                    color: AppColors.textSecondary),
                              ),
                            ),
                        ],
                      ),
                    ).animate().fadeIn(duration: 220.ms, delay: 70.ms),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 4)),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                      child: Text(
                        'Complete these to restore your momentum.',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ).animate().fadeIn(duration: 200.ms, delay: 80.ms),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 10)),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final task = visibleRecoveryTasks[index];
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                          child: _RecoveryTaskRow(task: task),
                        )
                            .animate()
                            .fadeIn(
                                duration: 200.ms,
                                delay: (70 + index * 30).ms)
                            .slideY(begin: 0.04, end: 0);
                      },
                      childCount: visibleRecoveryTasks.length,
                    ),
                  ),
                ],

                // ── Upcoming Tasks Section ───────────────────────────────────
                if (upcomingTasks.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: GestureDetector(
                        onTap: () => setState(
                            () => _upcomingExpanded = !_upcomingExpanded),
                        child: Row(
                          children: [
                            Text('Upcoming tasks',
                                style: AppTextStyles.labelMedium.copyWith(
                                    color: AppColors.textSecondary)),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                '${upcomingTasks.length}',
                                style: AppTextStyles.labelSmall.copyWith(
                                    color: AppColors.textSecondary),
                              ),
                            ),
                            const Spacer(),
                            AnimatedRotation(
                              turns: _upcomingExpanded ? 0.5 : 0,
                              duration: const Duration(milliseconds: 200),
                              child: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ).animate().fadeIn(duration: 200.ms),
                  ),
                  if (_upcomingExpanded)
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final task = upcomingTasks[index];
                          return Padding(
                            padding:
                                const EdgeInsets.fromLTRB(20, 8, 20, 0),
                            child: _UpcomingTaskRow(task: task),
                          )
                              .animate()
                              .fadeIn(
                                  duration: 180.ms,
                                  delay: (index * 25).ms)
                              .slideY(begin: 0.03, end: 0);
                        },
                        childCount: upcomingTasks.length,
                      ),
                    ),
                ],

                const SliverToBoxAdapter(child: SizedBox(height: 20)),

                // ── Routines Section ─────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _SectionHeader(
                      title: 'Routines',
                      onManage: () => context.push('/routines'),
                      onAdd: () => context.push('/routines/create'),
                    ),
                  ).animate().fadeIn(duration: 220.ms, delay: 80.ms),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 10)),

                if (routines.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 32),
                      child: Center(
                        child: Text(
                          'No routines yet',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ).animate().fadeIn(duration: 200.ms),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final routine = routines[index];
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                          child: _RoutineCard(routine: routine),
                        )
                            .animate()
                            .fadeIn(
                                duration: 200.ms,
                                delay: (80 + index * 30).ms)
                            .slideY(begin: 0.04, end: 0);
                      },
                      childCount: routines.length,
                    ),
                  ),
              ],

              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Section Header ─────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final int? count;
  final VoidCallback? onAdd;
  final VoidCallback? onManage;

  const _SectionHeader({
    required this.title,
    this.count,
    this.onAdd,
    this.onManage,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title, style: AppTextStyles.headingSmall),
        if (count != null) ...[
          const SizedBox(width: 8),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              '$count',
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
        const Spacer(),
        if (onManage != null)
          GestureDetector(
            onTap: onManage,
            child: Text(
              'Manage',
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        if (onManage != null && onAdd != null)
          const SizedBox(width: 12),
        if (onAdd != null)
          GestureDetector(
            onTap: onAdd,
            child: const Icon(
              Icons.add_rounded,
              size: 22,
              color: AppColors.textSecondary,
            ),
          ),
      ],
    );
  }
}

// ── Score Chip ──────────────────────────────────────────────────────────────

class _ScoreChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _ScoreChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded,
                size: 14, color: AppColors.accent),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.labelMedium
                  .copyWith(color: AppColors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Streak Chip ─────────────────────────────────────────────────────────────

class _StreakChip extends StatelessWidget {
  final int days;
  final VoidCallback onTap;

  const _StreakChip({required this.days, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🔥', style: TextStyle(fontSize: 13)),
            const SizedBox(width: 6),
            Text(
              '$days days',
              style: AppTextStyles.labelMedium
                  .copyWith(color: AppColors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Task Row ────────────────────────────────────────────────────────────────

class _TaskRow extends ConsumerWidget {
  final TaskModel task;

  const _TaskRow({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCompleted = task.status == TaskStatus.completed;
    final isCarried = task.status == TaskStatus.carriedOver;

    return GestureDetector(
      onTap: () => context.push('/tasks/${task.id}'),
      onLongPress: () => context.push('/tasks/${task.id}/edit'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            // Checkbox
            GestureDetector(
              onTap: () {
                ref.read(tasksProvider.notifier).toggleComplete(task.id);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: isCompleted
                      ? AppColors.accent
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(
                    color: isCompleted
                        ? AppColors.accent
                        : AppColors.border,
                    width: 1.5,
                  ),
                ),
                child: isCompleted
                    ? const Icon(Icons.check_rounded,
                        size: 14, color: AppColors.background)
                    : null,
              ),
            ),
            const SizedBox(width: 12),

            // Title
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      task.title,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: isCompleted
                            ? AppColors.textMuted
                            : AppColors.textPrimary,
                        decoration: isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        decorationColor: AppColors.textMuted,
                      ),
                    ),
                  ),
                  if (isCarried) ...[
                    const SizedBox(width: 8),
                    Text(
                      '(carried)',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => context.push('/tasks/${task.id}/edit'),
              child: const Icon(Icons.edit_outlined,
                  size: 16, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Recovery Task Row ────────────────────────────────────────────────────────

class _RecoveryTaskRow extends ConsumerWidget {
  final RecoveryTask task;

  const _RecoveryTaskRow({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = task.status == RecoveryStatus.completed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: done ? AppColors.border.withValues(alpha: 0.4) : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              final notifier = ref.read(recoveryTasksProvider.notifier);
              done
                  ? notifier.uncompleteTask(task.id)
                  : notifier.completeTask(task.id);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: done ? AppColors.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(
                  color: done ? AppColors.accent : AppColors.border,
                  width: 1.5,
                ),
              ),
              child: done
                  ? const Icon(Icons.check_rounded,
                      size: 14, color: Colors.white)
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              task.title,
              style: AppTextStyles.bodyMedium.copyWith(
                color: done ? AppColors.textMuted : null,
                decoration:
                    done ? TextDecoration.lineThrough : TextDecoration.none,
                decorationColor: AppColors.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              '+${task.points}',
              style: AppTextStyles.caption.copyWith(
                color: done
                    ? AppColors.textMuted
                    : AppColors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Upcoming Task Row (compact) ──────────────────────────────────────────────

class _UpcomingTaskRow extends StatelessWidget {
  final TaskModel task;

  const _UpcomingTaskRow({required this.task});

  @override
  Widget build(BuildContext context) {
    final dateLabel = task.scheduledDate != null
        ? DateFormat('EEE, MMM d').format(task.scheduledDate!)
        : '';

    return GestureDetector(
      onTap: () => context.push('/tasks/${task.id}/edit'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_rounded,
                size: 13, color: AppColors.textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                task.title,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              dateLabel,
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Routine Card ────────────────────────────────────────────────────────────

class _RoutineCard extends ConsumerStatefulWidget {
  final RoutineModel routine;

  const _RoutineCard({required this.routine});

  @override
  ConsumerState<_RoutineCard> createState() => _RoutineCardState();
}

class _RoutineCardState extends ConsumerState<_RoutineCard> {
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  bool _showLogForm = false;

  List<RoutineLog> _todayLogs() {
    final now = DateTime.now();
    return widget.routine.recentLogs
        .where((l) =>
            l.date.year == now.year &&
            l.date.month == now.month &&
            l.date.day == now.day)
        .toList();
  }

  String _formatMins(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (isStart ? _startTime : _endTime) ?? TimeOfDay.now(),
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
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
    });
  }

  void _logTime() {
    TimeOfDayModel? actualStart;
    TimeOfDayModel? actualEnd;
    int minutesLogged = widget.routine.totalMinutes;

    if (_startTime != null && _endTime != null) {
      actualStart =
          TimeOfDayModel(hour: _startTime!.hour, minute: _startTime!.minute);
      actualEnd =
          TimeOfDayModel(hour: _endTime!.hour, minute: _endTime!.minute);
      final startMins = _startTime!.hour * 60 + _startTime!.minute;
      final endMins = _endTime!.hour * 60 + _endTime!.minute;
      int diff = endMins - startMins;
      if (diff < 0) diff += 1440; // cross-midnight (e.g. 11 PM → 12:15 AM)
      minutesLogged = diff.clamp(0, 1440);
    }

    ref.read(routinesProvider.notifier).logTime(
          widget.routine.id,
          RoutineLog(
            date: DateTime.now(),
            minutesLogged: minutesLogged,
            actualStart: actualStart,
            actualEnd: actualEnd,
          ),
        );
    // Stay expanded to show updated history; just close the form
    setState(() {
      _startTime = null;
      _endTime = null;
      _showLogForm = false;
    });
  }

  /// Expands/collapses this routine's logging area. Not logged yet → opens
  /// the log form; already logged → shows today's log history.
  void _toggleLog({required bool isExpanded, required bool isLoggedToday}) {
    ref.read(expandedRoutineIdProvider.notifier).state =
        isExpanded ? null : widget.routine.id;
    setState(() => _showLogForm = !isLoggedToday);
  }

  @override
  Widget build(BuildContext context) {
    final expandedId = ref.watch(expandedRoutineIdProvider);
    final isExpanded = expandedId == widget.routine.id;
    final todayLogs = _todayLogs();
    final isLoggedToday = todayLogs.isNotEmpty;
    final totalMinsToday =
        todayLogs.fold(0, (sum, l) => sum + l.minutesLogged);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isExpanded ? AppColors.accent : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card header — left half opens routine detail, right half
          // expands/collapses logging (same as the Log button).
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.push('/routines/${widget.routine.id}'),
            child: Stack(
            children: [
            Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.routine.name,
                                style: AppTextStyles.labelLarge),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Text(widget.routine.durationLabel,
                                    style: AppTextStyles.bodySmall),
                                if (widget.routine.plannedTimeLabel !=
                                    null) ...[
                                  Text('  ·  ',
                                      style: AppTextStyles.bodySmall),
                                  Text(widget.routine.plannedTimeLabel!,
                                      style: AppTextStyles.bodySmall),
                                ],
                              ],
                            ),
                          ],
                        ),
                    ),
                    const SizedBox(width: 10),
                    // "Log" / "Logged" button
                    GestureDetector(
                      onTap: () => _toggleLog(
                          isExpanded: isExpanded,
                          isLoggedToday: isLoggedToday),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: (!isLoggedToday && isExpanded)
                              ? AppColors.accent.withValues(alpha: 0.10)
                              : AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: (!isLoggedToday && isExpanded)
                                ? AppColors.accent
                                : AppColors.border,
                          ),
                        ),
                        child: Text(
                          isLoggedToday ? 'Logged' : 'Log',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: (!isLoggedToday && isExpanded)
                                ? AppColors.accent
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _RoutineProgressBar(
                  logged: totalMinsToday,
                  planned: widget.routine.totalMinutes,
                  formatMins: _formatMins,
                ),
              ],
            ),
          ),
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: 0.5,
                  heightFactor: 1,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _toggleLog(
                        isExpanded: isExpanded,
                        isLoggedToday: isLoggedToday),
                  ),
                ),
              ),
            ),
            ],
          ),
          ),

          // Expandable content
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: isExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            // Not logged yet today → the form (also when expanded from a
            // home screen widget); logged → history, unless "log again".
            secondChild: (_showLogForm || !isLoggedToday)
                ? _RoutineLogPanel(
                    startTime: _startTime,
                    endTime: _endTime,
                    onPickStart: () => _pickTime(isStart: true),
                    onPickEnd: () => _pickTime(isStart: false),
                    onDone: _logTime,
                    onCancel: todayLogs.isNotEmpty
                        ? () => setState(() => _showLogForm = false)
                        : () {
                            ref
                                .read(expandedRoutineIdProvider.notifier)
                                .state = null;
                            setState(() => _showLogForm = false);
                          },
                  )
                : _LogHistoryPanel(
                    todayLogs: todayLogs,
                    formatMins: _formatMins,
                    onLogAgain: () => setState(() => _showLogForm = true),
                    onCancel: () {
                      ref
                          .read(expandedRoutineIdProvider.notifier)
                          .state = null;
                      setState(() => _showLogForm = false);
                    },
                    onDeleteLog: (index) {
                      final log = todayLogs[index];
                      ref
                          .read(routinesProvider.notifier)
                          .deleteRoutineLog(widget.routine.id, log);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Routine Log Panel ────────────────────────────────────────────────────────

class _RoutineLogPanel extends StatelessWidget {
  final TimeOfDay? startTime;
  final TimeOfDay? endTime;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;
  final VoidCallback onDone;
  final VoidCallback? onCancel;

  const _RoutineLogPanel({
    required this.startTime,
    required this.endTime,
    required this.onPickStart,
    required this.onPickEnd,
    required this.onDone,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(color: AppColors.border, height: 1),
          const SizedBox(height: 12),
          Text(
            'Log actual time',
            style: AppTextStyles.labelMedium
                .copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _TimePicker(
                  label: 'Start',
                  time: startTime,
                  onTap: onPickStart,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _TimePicker(
                  label: 'End',
                  time: endTime,
                  onTap: onPickEnd,
                ),
              ),
            ],
          ),
          if (startTime != null && endTime != null) ...[
            const SizedBox(height: 8),
            Builder(builder: (context) {
              final startMins = startTime!.hour * 60 + startTime!.minute;
              final endMins = endTime!.hour * 60 + endTime!.minute;
              int diff = endMins - startMins;
              if (diff < 0) diff += 1440; // cross-midnight
              diff = diff.clamp(0, 1440);
              final h = diff ~/ 60;
              final m = diff % 60;
              return Text(
                'Duration: ${h > 0 ? '${h}h ${m}m' : '${m}m'}',
                style:
                    AppTextStyles.caption.copyWith(color: AppColors.accent),
              );
            }),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              if (onCancel != null) ...[
                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: OutlinedButton(
                      onPressed: onCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        'Cancel',
                        style: AppTextStyles.labelLarge
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 42,
                  child: ElevatedButton(
                    onPressed: (startTime != null && endTime != null)
                        ? onDone
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.background,
                      disabledBackgroundColor: AppColors.surfaceElevated,
                      disabledForegroundColor: AppColors.textMuted,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                      elevation: 0,
                    ),
                    child: Text('Done', style: AppTextStyles.labelLarge),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Log History Panel ────────────────────────────────────────────────────────

class _LogHistoryPanel extends StatelessWidget {
  final List<RoutineLog> todayLogs;
  final String Function(int) formatMins;
  final VoidCallback onLogAgain;
  final VoidCallback? onCancel;
  final void Function(int logIndex)? onDeleteLog;

  const _LogHistoryPanel({
    required this.todayLogs,
    required this.formatMins,
    required this.onLogAgain,
    this.onCancel,
    this.onDeleteLog,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(color: AppColors.border, height: 1),
          const SizedBox(height: 12),
          Text(
            "Today's sessions",
            style: AppTextStyles.labelMedium
                .copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          ...todayLogs.asMap().entries.map((entry) {
            final i = entry.key;
            final log = entry.value;
            final hasTime =
                log.actualStart != null && log.actualEnd != null;
            return Padding(
              padding: EdgeInsets.only(top: i > 0 ? 6 : 0, bottom: 2),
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
                  Expanded(
                    child: Text(
                      hasTime
                          ? '${log.actualStart!.format()} – ${log.actualEnd!.format()}  ·  ${formatMins(log.minutesLogged)}'
                          : formatMins(log.minutesLogged),
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                  if (onDeleteLog != null) ...[
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () => onDeleteLog!(i),
                      child: const Icon(Icons.close_rounded,
                          size: 14, color: AppColors.textMuted),
                    ),
                  ],
                ],
              ),
            );
          }),
          const SizedBox(height: 14),
          Row(
            children: [
              if (onCancel != null) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: onCancel,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Close',
                            style: AppTextStyles.labelMedium
                                .copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                flex: 2,
                child: GestureDetector(
                  onTap: onLogAgain,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.accent),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_rounded,
                            size: 15, color: AppColors.accent),
                        const SizedBox(width: 6),
                        Text(
                          'Log again',
                          style: AppTextStyles.labelMedium
                              .copyWith(color: AppColors.accent),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Time Picker Button ───────────────────────────────────────────────────────

class _TimePicker extends StatelessWidget {
  final String label;
  final TimeOfDay? time;
  final VoidCallback onTap;

  const _TimePicker({
    required this.label,
    required this.time,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.labelSmall),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: onTap,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: time != null ? AppColors.accent : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.access_time_rounded,
                    size: 15,
                    color: time != null
                        ? AppColors.accent
                        : AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(
                  time != null ? time!.format(context) : 'Tap to set',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: time != null
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Routine Progress Bar ─────────────────────────────────────────────────────

class _RoutineProgressBar extends StatelessWidget {
  final int logged;
  final int planned;
  final String Function(int) formatMins;

  const _RoutineProgressBar({
    required this.logged,
    required this.planned,
    required this.formatMins,
  });

  @override
  Widget build(BuildContext context) {
    final progress = planned > 0 ? (logged / planned).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Progress',
              style: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
            ),
            const Spacer(),
            Text(
              '${formatMins(logged)} / ${formatMins(planned)}',
              style: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: Stack(
            children: [
              Container(height: 3, color: AppColors.border),
              FractionallySizedBox(
                widthFactor: progress,
                child: Container(
                  height: 3,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.accentDim, AppColors.accent],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Empty Today State ─────────────────────────────────────────────────────────

class _EmptyTodayState extends StatelessWidget {
  final VoidCallback onAddTask;
  final VoidCallback onAddRoutine;

  const _EmptyTodayState({
    required this.onAddTask,
    required this.onAddRoutine,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 0, 40, 80),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.description_outlined,
            size: 48,
            color: AppColors.textPrimary.withValues(alpha: 0.25),
          ),
          const SizedBox(height: 20),
          Text(
            'Nothing scheduled for today.',
            style: AppTextStyles.bodyLarge
                .copyWith(color: AppColors.textPrimary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Add what you want to focus on.',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary.withValues(alpha: 0.8),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onAddTask,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.background,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text('Add task', style: AppTextStyles.labelLarge),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: onAddRoutine,
              child: Text(
                'Add routine',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.textSecondary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Suggestions bottom sheet ──────────────────────────────────────────────────

class _SuggestionsSheet extends ConsumerWidget {
  final Future<void> Function(RepeatTemplate) onAccept;
  final Future<void> Function(RepeatTemplate) onSkip;

  const _SuggestionsSheet({required this.onAccept, required this.onSkip});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestions = ref.watch(pendingSuggestionsProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.5,
      minChildSize: 0.3,
      maxChildSize: 0.85,
      expand: false,
      builder: (_, controller) => Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Text('Suggested for today',
                    style: AppTextStyles.headingSmall),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('Dismiss',
                      style: AppTextStyles.labelMedium
                          .copyWith(color: AppColors.textMuted)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'These are from your repeat templates. Add what fits today.',
              style:
                  AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: suggestions.isEmpty
                ? Center(
                    child: Text('All done!',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: AppColors.textMuted)),
                  )
                : ListView.separated(
                    controller: controller,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: suggestions.length,
                    separatorBuilder: (_, __) =>
                        const Divider(color: AppColors.border, height: 1),
                    itemBuilder: (_, i) {
                      final t = suggestions[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(t.title,
                                      style: AppTextStyles.bodyLarge),
                                  const SizedBox(height: 2),
                                  Text(t.scheduleLabel,
                                      style: AppTextStyles.caption.copyWith(
                                          color: AppColors.textMuted)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            TextButton(
                              onPressed: () => onSkip(t),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                minimumSize: Size.zero,
                                tapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text('Skip',
                                  style: AppTextStyles.labelMedium.copyWith(
                                      color: AppColors.textMuted)),
                            ),
                            const SizedBox(width: 4),
                            ElevatedButton(
                              onPressed: () => onAccept(t),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.accent,
                                foregroundColor: AppColors.background,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                minimumSize: Size.zero,
                                tapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              child: Text('Add',
                                  style: AppTextStyles.labelMedium.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
