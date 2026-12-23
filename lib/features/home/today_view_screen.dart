import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_components.dart';
import '../../core/utils/momentum_day.dart';
import '../../shared/widgets/scaffold_with_nav.dart';
import '../voice/voice_config.dart';
import '../voice/voice_controller.dart';
import '../voice/voice_platform.dart';
import '../voice/voice_sheet.dart';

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
    // Reminder notification buttons while the app is running.
    NotificationService.onOpenApp = () {
      if (mounted) context.go('/home');
    };
    NotificationService.onPendingActions = _applyReminderActions;
    _lifecycle = AppLifecycleListener(onResume: () {
      _applyReminderActions();
      _joinVoice();
    });
  }

  AppLifecycleListener? _lifecycle;
  bool _micVisible = true;

  /// The voice widget was listening when the app was opened: carry on here.
  void _joinVoice() {
    final voice = ref.read(voiceControllerProvider);
    if (mounted && voice.live && voice.onWidget) openVoice(context, ref);
  }

  /// The mic steps aside while scrolling down and returns on the way up.
  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final show = switch (n.direction) {
      ScrollDirection.reverse => false,
      ScrollDirection.forward => true,
      ScrollDirection.idle => _micVisible,
    };
    if (show != _micVisible) setState(() => _micVisible = show);
    return false;
  }

  /// Applies Done / Snooze tapped on reminder notifications (queued by the
  /// background handler) through the normal task logic.
  Future<void> _applyReminderActions() async {
    if (!mounted) return;
    try {
      await applyPendingTaskActions(ref.read);
    } catch (e, stack) {
      debugPrint('_applyReminderActions failed: $e\n$stack');
    }
  }

  @override
  void dispose() {
    NotificationService.onOpenApp = null;
    NotificationService.onPendingActions = null;
    HomeWidgetLinks.detach(_openFromWidget);
    _lifecycle?.dispose();
    super.dispose();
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

    final uid = ref.read(currentUserProvider).value?.uid ??
        FirebaseAuth.instance.currentUser?.uid;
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

      // Done / Snooze tapped while the app was closed: apply before the daily
      // reset, so a task done last night counts for last night.
      await _applyReminderActions();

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
          (hasHistory ||
              carriedTasks.isNotEmpty ||
              activeRecovery.isNotEmpty) &&
          mounted) {
        final last = lastVisit == null
            ? ''
            : '&last=${DateFormat('yyyy-MM-dd').format(lastVisit)}';
        // Wait for the check-in to close, so anything after it (suggestions
        // sheet, a widget or notification tap) opens on Today, not under it.
        await context.push(
            '/checkin?days=${LastVisitService.daysSince(lastVisit)}$last');
      }

      // Clean-up: key used by the old "Open Task" button.
      await prefs.remove('pending_open_task');

      // Suggestions sheet: at most once per day, on the first open (it used to
      // pop up on every fresh start). They stay in the "Suggested for today"
      // section on Today the rest of the day.
      const sheetDayKey = 'suggestions_sheet_day';
      final todayKey = momentumTodayKey();
      final suggestions = ref.read(pendingSuggestionsProvider);
      if (suggestions.isNotEmpty &&
          prefs.getString(sheetDayKey) != todayKey &&
          mounted) {
        await prefs.setString(sheetDayKey, todayKey);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showSuggestionsSheet();
        });
      }
    } catch (e, stack) {
      debugPrint('_checkReset failed: $e\n$stack');
    }

    // Startup is done: act on a pending home screen widget tap (and any
    // later ones while the app is open).
    if (mounted) {
      HomeWidgetLinks.attach(_openFromWidget);
      _joinVoice();
    }
  }

  /// Opens the screen a home screen widget tap points at (momentum://…).
  void _openFromWidget(Uri uri) {
    if (!mounted) return;
    final id = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
    switch (uri.host) {
      case 'add':
        context.go('/home');
        context.push('/tasks/create');
      case 'voice':
        context.go('/home');
        openVoice(context, ref);
      case 'task':
        context.go('/home');
        if (id != null) context.push('/tasks/$id');
      case 'routine':
        // Expanding the card opens its log form when not yet logged today.
        context.go('/home');
        if (id != null) {
          ref.read(expandedRoutineIdProvider.notifier).state = id;
        }
      default:
        context.go('/home');
    }
  }

  // ── Suggestion helpers ────────────────────────────────────────────────────

  Future<void> _acceptSuggestion(RepeatTemplate template) async {
    final today = momentumTodayKey();
    final now = DateTime.now();

    // Same name already on today's list → don't add a second copy. Record the
    // suggestion as accepted so it stops being offered today.
    if (hasDuplicateTodayTask(ref.read(todayTasksProvider), template.title)) {
      await HiveService.instance
          .saveSuggestionDecision(today, template.id, 'accepted');
      ref
          .read(todaySuggestionStateProvider.notifier)
          .update((s) => {...s, template.id: 'accepted'});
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
    ref
        .read(todaySuggestionStateProvider.notifier)
        .update((s) => {...s, template.id: 'accepted'});

    final updated = template.copyWith(consecutiveSkips: 0);
    await ref.read(repeatTemplatesProvider.notifier).updateTemplate(updated);
  }

  Future<void> _skipSuggestion(RepeatTemplate template) async {
    final today = momentumTodayKey();
    final newSkips = template.consecutiveSkips + 1;

    await HiveService.instance
        .saveSuggestionDecision(today, template.id, 'skipped');
    ref
        .read(todaySuggestionStateProvider.notifier)
        .update((s) => {...s, template.id: 'skipped'});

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
          style:
              AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
            child: Text('Keep suggesting',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.textSecondary)),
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
    final carriedTasks = [...ref.watch(carriedOverTasksProvider)]
      ..sort((a, b) => (b.carriedDays ?? 1).compareTo(a.carriedDays ?? 1));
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

    final tasksLeft =
        tasks.where((t) => t.status != TaskStatus.completed).length;
    final now = DateTime.now();
    final routinesLogged = routines
        .where((r) => r.recentLogs.any((l) => happenedMomentumToday(l.date)))
        .length;

    // One flat list of sections; spacing between groups is uniform.
    final sections = <Widget>[
      _TodayHeader(now: now),
      _ScoreCard(
        score: score,
        streakDays: streak.current,
        onOpenScore: () => context.push('/scores'),
        onOpenStreak: () => context.push('/streaks'),
      ),
      if (pendingSuggestions.isNotEmpty)
        _SuggestionsGroup(
          suggestions: pendingSuggestions,
          expanded: _suggestionsExpanded,
          onToggle: () =>
              setState(() => _suggestionsExpanded = !_suggestionsExpanded),
          onAccept: _acceptSuggestion,
          onSkip: _skipSuggestion,
        ),
      if (isEmpty)
        _EmptyTodayState(
          onAddTask: () => context.push('/tasks/create'),
          onAddRoutine: () => context.push('/routines/create'),
        )
      else ...[
        // ── Tasks ────────────────────────────────────────────────────────
        _Section(
          header: SectionHeader(
            title: 'Tasks',
            detail: tasks.isEmpty
                ? null
                : tasksLeft == 0
                    ? 'all done'
                    : '$tasksLeft of ${tasks.length} left',
          ),
          child: GroupCard(
            tone: GroupTone.raised,
            children: [
              if (tasks.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text('Nothing planned yet.',
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.textSecondary)),
                ),
              for (final t in tasks) _TaskRow(task: t),
              _AddRow(
                label: 'Add a task',
                onTap: () => context.push('/tasks/create'),
              ),
            ],
          ),
        ),

        // ── Carried over ────────────────────────────────────────────────
        if (carriedTasks.isNotEmpty)
          _Section(
            header: const SectionHeader(
                title: 'Carried over', detail: 'from earlier days'),
            child: GroupCard(
              children: [for (final t in carriedTasks) _CarriedRow(task: t)],
            ),
          ),

        // ── Recovery ────────────────────────────────────────────────────
        if (visibleRecoveryTasks.isNotEmpty)
          _Section(
            header: SectionHeader(
              title: 'Recovery',
              detail:
                  recoveryTasks.isEmpty ? 'all done' : 'keeps your streak safe',
            ),
            child: GroupCard(
              tone: GroupTone.violet,
              children: [
                for (final t in visibleRecoveryTasks) _RecoveryTaskRow(task: t),
              ],
            ),
          ),

        // ── Upcoming (collapsible) ──────────────────────────────────────
        if (upcomingTasks.isNotEmpty)
          _UpcomingGroup(
            tasks: upcomingTasks,
            expanded: _upcomingExpanded,
            onToggle: () =>
                setState(() => _upcomingExpanded = !_upcomingExpanded),
          ),

        // ── Routines ────────────────────────────────────────────────────
        _Section(
          header: SectionHeader(
            title: 'Routines',
            detail: routines.isEmpty
                ? null
                : '$routinesLogged of ${routines.length} logged',
            action: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _QuietLink(
                    label: 'Manage', onTap: () => context.push('/routines')),
                IconButton(
                  tooltip: 'New routine',
                  onPressed: () => context.push('/routines/create'),
                  icon: const Icon(Icons.add_rounded,
                      color: AppColors.accentText, size: 22),
                ),
              ],
            ),
          ),
          child: routines.isEmpty
              ? GroupCard(children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Text('No routines for today.',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: AppColors.textSecondary)),
                  ),
                ])
              : Column(
                  children: [
                    for (var i = 0; i < routines.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      _RoutineCard(routine: routines[i]),
                    ],
                  ],
                ),
        ),
      ],
    ];

    final showMic =
        VoicePlatform.supported && ref.watch(voiceConfigProvider).micOnToday;

    return ScaffoldWithNav(
      showNav: false,
      child: SafeArea(
        child: Stack(children: [
          NotificationListener<UserScrollNotification>(
            onNotification: _onScroll,
            child: RefreshIndicator(
              color: AppColors.accent,
              backgroundColor: AppColors.surfaceElevated,
              onRefresh: () async {
                await Future.delayed(const Duration(milliseconds: 300));
              },
              child: ListView.separated(
                // Room to scroll the last row clear of the mic.
                padding: EdgeInsets.fromLTRB(20, 18, 20, showMic ? 96 : 40),
                itemCount: sections.length,
                separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 18 : 28),
                itemBuilder: (_, i) => sections[i]
                    .animate()
                    .fadeIn(duration: 220.ms, delay: (i * 35).ms)
                    .slideY(begin: 0.03, end: 0),
              ),
            ),
          ),
          if (showMic)
            Positioned(
              right: 20,
              bottom: 20,
              child: VoiceMicButton(visible: _micVisible),
            ),
        ]),
      ),
    );
  }
}

// ── Layout helpers ────────────────────────────────────────────────────────────

class _Section extends StatelessWidget {
  final Widget header;
  final Widget child;

  const _Section({required this.header, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [header, const SizedBox(height: 12), child],
    );
  }
}

class _QuietLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuietLink({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.textSecondary,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        minimumSize: const Size(0, 40),
      ),
      child: Text(label,
          style: AppTextStyles.labelLarge
              .copyWith(color: AppColors.textSecondary)),
    );
  }
}

/// Compact action button used inside rows: blue gradient or blue wash.
class _RowButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool primary;

  const _RowButton({
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
          gradient: primary ? AppGradients.primary : null,
          color: primary ? null : AppColors.accentWash,
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: primary ? null : Border.all(color: AppColors.accentBorder),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.control),
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Text(
              label,
              style: AppTextStyles.labelLarge.copyWith(
                color: primary ? AppColors.onAccent : AppColors.accentSoftText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Last row of the Tasks group: "+ Add a task".
class _AddRow extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _AddRow({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 54,
        child: Row(
          children: [
            const SizedBox(
              width: 34,
              child: Icon(Icons.add_rounded,
                  size: 22, color: AppColors.accentText),
            ),
            const SizedBox(width: 6),
            Text(label,
                style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.accentText, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

// ── Header ────────────────────────────────────────────────────────────────────

class _TodayHeader extends StatelessWidget {
  final DateTime now;

  const _TodayHeader({required this.now});

  String get _greeting {
    final h = now.hour;
    if (h >= 5 && h < 12) return 'Good morning';
    if (h >= 12 && h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_greeting,
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: Text('Today', style: AppTextStyles.displayMedium)),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                // The Momentum day: after midnight it's still yesterday
                // until the 2:30 AM reset.
                DateFormat('EEE, d MMM').format(momentumToday(now)),
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ── Score card ────────────────────────────────────────────────────────────────

class _ScoreCard extends StatelessWidget {
  final ScoreState score;
  final int streakDays;
  final VoidCallback onOpenScore;
  final VoidCallback onOpenStreak;

  const _ScoreCard({
    required this.score,
    required this.streakDays,
    required this.onOpenScore,
    required this.onOpenStreak,
  });

  @override
  Widget build(BuildContext context) {
    Widget line(String label, int value, int max) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(
                  child: Text(label,
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary))),
              Text.rich(TextSpan(
                text: '$value',
                style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textPrimary, fontWeight: FontWeight.w700),
                children: [
                  TextSpan(
                    text: max > 0 ? ' / $max' : '',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textMuted),
                  ),
                ],
              )),
            ],
          ),
        );

    return AppCard(
      onTap: onOpenScore,
      padding: const EdgeInsets.fromLTRB(16, 14, 18, 14),
      child: Row(
        children: [
          ScoreGauge(score: score.today, size: 86),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                line('Tasks', score.tasksPoints, 50),
                line('Routines', score.routinesPoints, 40),
                line('Consistency', score.consistencyPoints, 10),
                if (score.recoveryPoints > 0)
                  line('Recovery bonus', score.recoveryPoints, 0),
                const SizedBox(height: 6),
                const Divider(height: 1),
                InkWell(
                  onTap: onOpenStreak,
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 2),
                    child: Row(
                      children: [
                        const Icon(Icons.local_fire_department_rounded,
                            size: 16, color: AppColors.streak),
                        const SizedBox(width: 6),
                        Text(
                          streakDays == 1
                              ? '1-day streak'
                              : '$streakDays-day streak',
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.textPrimary),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Suggestions ───────────────────────────────────────────────────────────────

class _SuggestionsGroup extends StatelessWidget {
  final List<RepeatTemplate> suggestions;
  final bool expanded;
  final VoidCallback onToggle;
  final Future<void> Function(RepeatTemplate) onAccept;
  final Future<void> Function(RepeatTemplate) onSkip;

  const _SuggestionsGroup({
    required this.suggestions,
    required this.expanded,
    required this.onToggle,
    required this.onAccept,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(AppRadii.chip),
          child: SizedBox(
            height: 36,
            child: GroupLabel(
              'Suggested for today · ${suggestions.length}',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => context.push('/settings/repeat-templates'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text('Manage',
                        style: AppTextStyles.labelMedium
                            .copyWith(color: AppColors.accentSoftText)),
                  ),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(Icons.keyboard_arrow_down_rounded,
                        size: 20, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (expanded) ...[
          const SizedBox(height: 8),
          GroupCard(
            children: [
              for (final t in suggestions)
                SizedBox(
                  height: 64,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodyMedium
                                    .copyWith(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(t.scheduleLabel,
                                style: AppTextStyles.bodySmall),
                          ],
                        ),
                      ),
                      _QuietLink(label: 'Skip', onTap: () => onSkip(t)),
                      _RowButton(
                          label: 'Add',
                          primary: true,
                          onTap: () => onAccept(t)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

// ── Task row ──────────────────────────────────────────────────────────────────

String _effortLabel(TaskEffort e) => switch (e) {
      TaskEffort.low => 'Low',
      TaskEffort.medium => 'Medium',
      TaskEffort.high => 'High',
    };

class _TaskRow extends ConsumerWidget {
  final TaskModel task;

  const _TaskRow({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCompleted = task.status == TaskStatus.completed;
    final isCarried = task.status == TaskStatus.carriedOver;
    final meta = [
      _effortLabel(task.effort),
      if (task.reminderAt != null)
        DateFormat('h:mm a').format(task.reminderAt!),
    ].join(' · ');

    return InkWell(
      onTap: () => context.push('/tasks/${task.id}'),
      onLongPress: () => context.push('/tasks/${task.id}/edit'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Row(
          children: [
            InkResponse(
              onTap: () =>
                  ref.read(tasksProvider.notifier).toggleComplete(task.id),
              radius: 24,
              child: SizedBox(
                width: 34,
                height: 44,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AppCheck(checked: isCompleted),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isCompleted
                            ? AppColors.textMuted
                            : AppColors.textPrimary,
                        decoration:
                            isCompleted ? TextDecoration.lineThrough : null,
                        decorationColor: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      meta,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: isCompleted
                            ? AppColors.textDisabled
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isCarried) ...[
              const AppTag('carried'),
              const SizedBox(width: 4),
            ],
            IconButton(
              tooltip: 'Edit task',
              onPressed: () => context.push('/tasks/${task.id}/edit'),
              icon: const Icon(Icons.edit_outlined,
                  size: 18, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Carried-over row ──────────────────────────────────────────────────────────

class _CarriedRow extends ConsumerWidget {
  final TaskModel task;

  const _CarriedRow({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = (task.carriedDays ?? 1).clamp(1, 3);
    return InkWell(
      onTap: () => context.push('/recovery/${task.id}'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 74),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(task.title,
                        style: AppTextStyles.bodyLarge
                            .copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    AppTag(
                      days >= 2
                          ? 'Day $days of 3 · expires tomorrow'
                          : 'Day $days of 3',
                      tone: days >= 2 ? TagTone.warning : TagTone.neutral,
                      pill: true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            _RowButton(
              label: 'Add to today',
              onTap: () {
                if (hasDuplicateTodayTask(
                    ref.read(todayTasksProvider), task.title,
                    excludeId: task.id)) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('“${task.title}” already exists for today'),
                  ));
                  return;
                }
                ref.read(tasksProvider.notifier).bringToToday(task.id);
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ── Recovery task row ─────────────────────────────────────────────────────────

class _RecoveryTaskRow extends ConsumerWidget {
  final RecoveryTask task;

  const _RecoveryTaskRow({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = task.status == RecoveryStatus.completed;
    String? source;
    if (task.sourceTaskId != null) {
      for (final t in ref.watch(tasksProvider)) {
        if (t.id == task.sourceTaskId) source = t.title;
      }
    }
    final meta = [
      'Level ${task.level}',
      if (source != null) 'for “$source”',
    ].join(' · ');

    return InkWell(
      onTap: () {
        final notifier = ref.read(recoveryTasksProvider.notifier);
        done
            ? notifier.uncompleteTask(task.id)
            : notifier.completeTask(task.id);
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: Align(
                alignment: Alignment.centerLeft,
                child: AppCheck(checked: done, violet: true),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontWeight: FontWeight.w600,
                        color:
                            done ? AppColors.textMuted : AppColors.textPrimary,
                        decoration: done ? TextDecoration.lineThrough : null,
                        decorationColor: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(meta, style: AppTextStyles.bodySmall),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            AppTag('+${task.points}',
                tone: done ? TagTone.neutral : TagTone.violet, pill: true),
          ],
        ),
      ),
    );
  }
}

// ── Upcoming ──────────────────────────────────────────────────────────────────

class _UpcomingGroup extends StatelessWidget {
  final List<TaskModel> tasks;
  final bool expanded;
  final VoidCallback onToggle;

  const _UpcomingGroup({
    required this.tasks,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(AppRadii.chip),
          child: SizedBox(
            height: 36,
            child: GroupLabel(
              'Upcoming · ${tasks.length}',
              leading: const Icon(Icons.event_outlined,
                  size: 16, color: AppColors.textSecondary),
              trailing: AnimatedRotation(
                turns: expanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(Icons.keyboard_arrow_down_rounded,
                    size: 20, color: AppColors.textSecondary),
              ),
            ),
          ),
        ),
        if (expanded) ...[
          const SizedBox(height: 8),
          GroupCard(
              children: [for (final t in tasks) _UpcomingTaskRow(task: t)]),
        ],
      ],
    );
  }
}

class _UpcomingTaskRow extends StatelessWidget {
  final TaskModel task;

  const _UpcomingTaskRow({required this.task});

  @override
  Widget build(BuildContext context) {
    final dateLabel = task.scheduledDate != null
        ? DateFormat('EEE, d MMM').format(task.scheduledDate!)
        : '';
    return InkWell(
      onTap: () => context.push('/tasks/${task.id}/edit'),
      child: SizedBox(
        height: 54,
        child: Row(
          children: [
            Expanded(
              child: Text(task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMedium),
            ),
            const SizedBox(width: 8),
            Text(dateLabel, style: AppTextStyles.bodySmall),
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
    return widget.routine.recentLogs
        .where((l) => happenedMomentumToday(l.date))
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
    final totalMinsToday = todayLogs.fold(0, (sum, l) => sum + l.minutesLogged);
    final planned = widget.routine.totalMinutes;
    final meta = [
      widget.routine.durationLabel,
      if (widget.routine.plannedTimeLabel != null)
        widget.routine.plannedTimeLabel!,
    ].join(' · ');

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        gradient: AppGradients.card,
        borderRadius: BorderRadius.circular(AppRadii.cardLarge),
        border: Border.all(
          color: isExpanded ? AppColors.accent : AppColors.border,
          width: isExpanded ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Card header — left half opens routine detail, right half
          // expands/collapses logging (same as the Log button).
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.push('/routines/${widget.routine.id}'),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(widget.routine.name,
                                    style: AppTextStyles.bodyLarge
                                        .copyWith(fontWeight: FontWeight.w600)),
                                const SizedBox(height: 3),
                                Text(meta, style: AppTextStyles.bodySmall),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          if (isLoggedToday)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.check_rounded,
                                    size: 18, color: AppColors.accentSoftText),
                                const SizedBox(width: 4),
                                Text('Logged',
                                    style: AppTextStyles.labelLarge.copyWith(
                                        color: AppColors.accentSoftText,
                                        fontWeight: FontWeight.w700)),
                              ],
                            )
                          else
                            _RowButton(
                              label: 'Log time',
                              onTap: () => _toggleLog(
                                  isExpanded: isExpanded,
                                  isLoggedToday: isLoggedToday),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Text('Progress',
                              style: AppTextStyles.caption
                                  .copyWith(color: AppColors.textSecondary)),
                          const Spacer(),
                          Text(
                            '${_formatMins(totalMinsToday)} / ${_formatMins(planned)}',
                            style: AppTextStyles.caption
                                .copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      AppProgressBar(
                          value: planned > 0 ? totalMinsToday / planned : 0),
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
                            ref.read(expandedRoutineIdProvider.notifier).state =
                                null;
                            setState(() => _showLogForm = false);
                          },
                  )
                : _LogHistoryPanel(
                    todayLogs: todayLogs,
                    formatMins: _formatMins,
                    onLogAgain: () => setState(() => _showLogForm = true),
                    onCancel: () {
                      ref.read(expandedRoutineIdProvider.notifier).state = null;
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
    String? duration;
    if (startTime != null && endTime != null) {
      final startMins = startTime!.hour * 60 + startTime!.minute;
      final endMins = endTime!.hour * 60 + endTime!.minute;
      int diff = endMins - startMins;
      if (diff < 0) diff += 1440; // cross-midnight
      diff = diff.clamp(0, 1440);
      final h = diff ~/ 60;
      final m = diff % 60;
      duration = h > 0 ? '${h}h ${m}m' : '${m}m';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(height: 1),
          const SizedBox(height: 14),
          Text('Log actual time',
              style: AppTextStyles.labelMedium
                  .copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _TimePicker(
                    label: 'Started', time: startTime, onTap: onPickStart),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.arrow_forward_rounded,
                    size: 16, color: AppColors.textSecondary),
              ),
              Expanded(
                child: _TimePicker(
                    label: 'Finished', time: endTime, onTap: onPickEnd),
              ),
            ],
          ),
          if (duration != null) ...[
            const SizedBox(height: 10),
            Text('Duration: $duration',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.accentText)),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              if (onCancel != null) ...[
                Expanded(
                  child: AppButton.ghost(
                      label: 'Cancel', fullWidth: true, onPressed: onCancel),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 2,
                child: AppButton(
                  label: 'Save log',
                  fullWidth: true,
                  onPressed:
                      (startTime != null && endTime != null) ? onDone : null,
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(height: 1),
          const SizedBox(height: 14),
          Text("Today's sessions",
              style: AppTextStyles.labelMedium
                  .copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          for (var i = 0; i < todayLogs.length; i++)
            Builder(builder: (_) {
              final log = todayLogs[i];
              final hasTime = log.actualStart != null && log.actualEnd != null;
              return SizedBox(
                height: 40,
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                          color: AppColors.accent, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        hasTime
                            ? '${log.actualStart!.format()} – ${log.actualEnd!.format()}  ·  ${formatMins(log.minutesLogged)}'
                            : formatMins(log.minutesLogged),
                        style: AppTextStyles.bodyMedium,
                      ),
                    ),
                    if (onDeleteLog != null)
                      IconButton(
                        tooltip: 'Remove this session',
                        onPressed: () => onDeleteLog!(i),
                        icon: const Icon(Icons.close_rounded,
                            size: 18, color: AppColors.textMuted),
                      ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 12),
          Row(
            children: [
              if (onCancel != null) ...[
                Expanded(
                  child: AppButton.ghost(
                      label: 'Close', fullWidth: true, onPressed: onCancel),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 2,
                child: AppButton.secondary(
                  label: 'Log again',
                  fullWidth: true,
                  leading: const Icon(Icons.add_rounded,
                      size: 18, color: AppColors.accentSoftText),
                  onPressed: onLogAgain,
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
    final set = time != null;
    return Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(color: set ? AppColors.accent : AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.control),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTextStyles.labelSmall),
                const SizedBox(height: 2),
                Text(
                  set ? time!.format(context) : 'Tap to set',
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: set ? AppColors.textPrimary : AppColors.textMuted,
                    fontWeight: set ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
    return AppCard(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.accentWash,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: const Icon(Icons.wb_sunny_outlined,
                size: 26, color: AppColors.accentSoftText),
          ),
          const SizedBox(height: 18),
          Text('Nothing planned yet',
              style: AppTextStyles.headingSmall, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text('Add what you want to focus on today.',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center),
          const SizedBox(height: 24),
          AppButton(label: 'Add task', fullWidth: true, onPressed: onAddTask),
          const SizedBox(height: 8),
          AppButton.ghost(
              label: 'Add routine', fullWidth: true, onPressed: onAddRoutine),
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textDisabled,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Text('Suggested for today',
                      style: AppTextStyles.headingMedium),
                ),
                _QuietLink(
                    label: 'Dismiss', onTap: () => Navigator.of(context).pop()),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'These are from your repeat templates. Add what fits today.',
              style: AppTextStyles.bodySmall,
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: suggestions.isEmpty
                ? Center(
                    child: Text('All done!',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: AppColors.textSecondary)),
                  )
                : ListView(
                    controller: controller,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    children: [
                      GroupCard(
                        children: [
                          for (final t in suggestions)
                            SizedBox(
                              height: 64,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(t.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.bodyMedium
                                                .copyWith(
                                                    fontWeight:
                                                        FontWeight.w600)),
                                        const SizedBox(height: 2),
                                        Text(t.scheduleLabel,
                                            style: AppTextStyles.bodySmall),
                                      ],
                                    ),
                                  ),
                                  _QuietLink(
                                      label: 'Skip', onTap: () => onSkip(t)),
                                  _RowButton(
                                      label: 'Add',
                                      primary: true,
                                      onTap: () => onAccept(t)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
