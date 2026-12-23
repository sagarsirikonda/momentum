import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/splash/splash_screen.dart';
import '../../features/onboarding/philosophy_intro_screen.dart';
import '../../features/onboarding/concept_intro_screen.dart';
import '../../features/onboarding/account_screen.dart';
import '../../features/onboarding/permissions_screen.dart';
import '../../features/onboarding/notification_prefs_screen.dart';
import '../../features/onboarding/onboarding_complete_screen.dart';
import '../../features/home/today_view_screen.dart';
import '../../features/tasks/task_creation_screen.dart';
import '../../features/tasks/task_editing_screen.dart';
import '../../features/tasks/task_detail_screen.dart';
import '../../features/tasks/task_carry_over_screen.dart';
import '../../features/routines/routines_list_screen.dart';
import '../../features/routines/create_routine_screen.dart';
import '../../features/routines/edit_routine_screen.dart';
import '../../features/routines/routine_detail_screen.dart';
import '../../features/recovery/recovery_required_screen.dart';
import '../../features/checkin/checkin_screen.dart';
import '../../features/recovery/recovery_detail_screen.dart';
import '../../features/recovery/recovery_feedback_screen.dart';
import '../../features/stats/streaks_screen.dart';
import '../../features/stats/scores_screen.dart';
import '../../features/stats/calendar_screen.dart';
import '../../features/stats/log_sheet_screen.dart';
import '../../features/stats/record_history_screen.dart';
import '../../features/stats/period_summary_screen.dart';
import '../../features/stats/insights_screen.dart';
import '../../features/settings/repeat_templates_screen.dart';
import '../../features/settings/settings_home_screen.dart';
import '../../features/settings/notification_settings_screen.dart';
import '../../features/settings/subscription_screen.dart';
import '../../features/settings/data_export_screen.dart';
import '../../features/settings/account_deletion_screen.dart';
import '../../features/settings/data_cleared_screen.dart';
import '../../features/states/emergency_skip_screen.dart';
import '../../features/states/sick_day_screen.dart';
import '../../features/states/streak_paused_screen.dart';
import '../../features/states/no_internet_screen.dart';
import '../../features/about/about_screen.dart';
import '../../features/about/terms_screen.dart';
import '../../features/about/privacy_screen.dart';
import '../../features/about/what_is_momentum_screen.dart';
import '../../features/about/how_to_use_screen.dart';
import '../../features/ai/ai_ask.dart';
import '../../features/ai/your_ai_screens.dart';
import '../../features/voice/voice_screens.dart';
import '../../shared/widgets/shell_scaffold.dart';

// Navigator keys — one per branch so each tab keeps its own stack
final _rootNavKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final _homeNavKey = GlobalKey<NavigatorState>(debugLabel: 'home');
final _calendarNavKey = GlobalKey<NavigatorState>(debugLabel: 'calendar');
final _recordNavKey = GlobalKey<NavigatorState>(debugLabel: 'record');
final _settingsNavKey = GlobalKey<NavigatorState>(debugLabel: 'settings');

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavKey,
    initialLocation: '/splash',
    debugLogDiagnostics: false,
    routes: [
      // ── Splash ───────────────────────────────────────────────────────
      GoRoute(
        path: '/splash',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const SplashScreen(),
      ),

      // ── Onboarding ───────────────────────────────────────────────────
      GoRoute(
        path: '/onboarding/philosophy',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const PhilosophyIntroScreen(),
      ),
      GoRoute(
        path: '/onboarding/account',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const AccountScreen(),
      ),
      GoRoute(
        path: '/onboarding/permissions',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const PermissionsScreen(),
      ),
      GoRoute(
        path: '/onboarding/concepts',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const ConceptIntroScreen(),
      ),
      GoRoute(
        path: '/onboarding/notification-prefs',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const NotificationPrefsScreen(),
      ),
      GoRoute(
        path: '/onboarding/complete',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const OnboardingCompleteScreen(),
      ),

      // ── Tasks (full-screen push, no nav) ─────────────────────────────
      GoRoute(
        path: '/tasks/create',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const TaskCreationScreen(),
      ),
      GoRoute(
        path: '/tasks/carry-over',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const TaskCarryOverScreen(),
      ),
      GoRoute(
        path: '/tasks/:id/edit',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) =>
            TaskEditingScreen(taskId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/tasks/:id',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) =>
            TaskDetailScreen(taskId: state.pathParameters['id']!),
      ),

      // ── Routines (full-screen push, no nav) ──────────────────────────
      GoRoute(
        path: '/routines',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const RoutinesListScreen(),
      ),
      GoRoute(
        path: '/routines/create',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const CreateRoutineScreen(),
      ),
      GoRoute(
        path: '/routines/:id/edit',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) =>
            EditRoutineScreen(routineId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/routines/:id',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) =>
            RoutineDetailScreen(routineId: state.pathParameters['id']!),
      ),

      // ── Morning check-in (after the daily reset) ─────────────────────
      GoRoute(
        path: '/checkin',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) {
          final q = state.uri.queryParameters;
          return CheckinScreen(
            daysAway: int.tryParse(q['days'] ?? '') ?? 1,
            lastVisit: DateTime.tryParse(q['last'] ?? ''),
          );
        },
      ),

      // ── Recovery (full-screen push, no nav) ──────────────────────────
      GoRoute(
        path: '/recovery',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const RecoveryRequiredScreen(),
      ),
      GoRoute(
        path: '/recovery/:id',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) =>
            RecoveryDetailScreen(taskId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/recovery/:id/feedback',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) =>
            RecoveryFeedbackScreen(taskId: state.pathParameters['id']!),
      ),

      // ── Stats push screens (no nav) ───────────────────────────────────
      GoRoute(
        path: '/streaks',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const StreaksScreen(),
      ),
      GoRoute(
        path: '/scores',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const ScoresScreen(),
      ),
      GoRoute(
        path: '/calendar/log',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) {
          final dateStr = state.uri.queryParameters['date'];
          final date =
              dateStr != null ? DateTime.parse(dateStr) : DateTime.now();
          return LogSheetScreen(date: date);
        },
      ),
      GoRoute(
        path: '/record/summary',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) {
          final q = state.uri.queryParameters;
          return PeriodSummaryScreen(
            range: q['range'] ?? 'this_week',
            customStart: q['start'],
            customEnd: q['end'],
          );
        },
      ),
      GoRoute(
        path: '/insights/ask',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) =>
            AiAnswerScreen(question: (state.extra as String?) ?? ''),
      ),
      GoRoute(
        path: '/insights/ai-consent',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) => AiConsentScreen(
            viewOnly: state.uri.queryParameters['view'] == '1'),
      ),
      GoRoute(
        path: '/settings/your-ai',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const YourAiScreen(),
      ),
      GoRoute(
        path: '/settings/your-ai/provider',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const AiProviderScreen(),
      ),
      GoRoute(
        path: '/settings/your-ai/model',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const AiModelScreen(),
      ),
      GoRoute(
        path: '/voice/setup',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const VoiceSetupScreen(),
      ),
      GoRoute(
        path: '/voice/consent',
        parentNavigatorKey: _rootNavKey,
        builder: (_, s) => VoiceConsentScreen(
            viewOnly: s.uri.queryParameters['view'] == '1'),
      ),
      GoRoute(
        path: '/settings/voice',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const VoiceSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/voice/sound',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const VoiceSoundScreen(),
      ),
      GoRoute(
        path: '/insights',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const InsightsScreen(),
      ),

      // ── Settings push screens (no nav) ────────────────────────────────
      GoRoute(
        path: '/settings/notifications',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const NotificationSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/subscription',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const SubscriptionScreen(),
      ),
      GoRoute(
        path: '/settings/export',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const DataExportScreen(),
      ),
      GoRoute(
        path: '/settings/delete-account',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const AccountDeletionScreen(),
      ),
      GoRoute(
        path: '/settings/repeat-templates',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const RepeatTemplatesScreen(),
      ),
      GoRoute(
        path: '/data-cleared',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const DataClearedScreen(),
      ),

      // ── Special states (no nav) ───────────────────────────────────────
      GoRoute(
        path: '/skip',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const EmergencySkipScreen(),
      ),
      GoRoute(
        path: '/sick-day',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const SickDayScreen(),
      ),
      GoRoute(
        path: '/streak-paused',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const StreakPausedScreen(),
      ),
      GoRoute(
        path: '/no-internet',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const NoInternetScreen(),
      ),

      // ── About (no nav) ────────────────────────────────────────────────
      GoRoute(
        path: '/what-is-momentum',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const WhatIsMomentumScreen(),
      ),
      GoRoute(
        path: '/how-to-use',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const HowToUseScreen(),
      ),
      GoRoute(
        path: '/about',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const AboutScreen(),
      ),
      GoRoute(
        path: '/terms',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const TermsScreen(),
      ),
      GoRoute(
        path: '/privacy',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const PrivacyScreen(),
      ),

      // ── Shell — persistent navbar wraps the 4 tab roots ───────────────
      StatefulShellRoute(
        parentNavigatorKey: _rootNavKey,
        builder: (_, __, shell) => ShellScaffold(navigationShell: shell),
        // Custom container: crossfades between tabs while keeping all branch
        // navigators alive (state preserved) via a Stack + AnimatedOpacity.
        navigatorContainerBuilder: (_, shell, children) => TabFadeContainer(
          navigationShell: shell,
          children: children,
        ),
        branches: [
          StatefulShellBranch(
            navigatorKey: _homeNavKey,
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, __) => const TodayViewScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _calendarNavKey,
            routes: [
              GoRoute(
                path: '/calendar',
                builder: (_, __) => const CalendarScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _recordNavKey,
            routes: [
              GoRoute(
                path: '/record',
                builder: (_, __) => const RecordHistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _settingsNavKey,
            routes: [
              GoRoute(
                path: '/account',
                builder: (_, __) => const SettingsHomeScreen(),
              ),
            ],
          ),
        ],
      ),
    ],

    errorBuilder: (_, state) => Scaffold(
      body: Center(
        child: Text('Route not found: ${state.uri}',
            style: const TextStyle(color: Colors.white)),
      ),
    ),
  );
});
