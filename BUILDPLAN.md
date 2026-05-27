# MOMENTUM — Build Plan & Functionality Reference

> Delete this file when all items are marked complete.

---

## Current State Audit

### Working (intentional)
- All screen navigation and routing (GoRouter, 42 screens)
- Splash → smart routing (new user / logged out / logged in)
- Full onboarding flow
- Sign out → account screen
- Delete account → clears everything, back to onboarding
- Task & routine CRUD (in-memory during session only)
- All settings UI, bottom nav, screen transitions
- Dark theme, Spectral font, design system consistent

### Mocked / Not Yet Real

#### Authentication
| Screen | Current | Expected |
|--------|---------|----------|
| Google Sign-in button | Navigates directly to home | Real OAuth via Firebase Auth |
| Email + password sign-in | Navigates, no validation | Firebase Auth with error handling |
| Forgot password | Navigates (does nothing) | Firebase `sendPasswordResetEmail` |
| Continue without account | Navigates as if logged in | Firebase anonymous auth (guest mode) |

#### Data Persistence
- Tasks and routines live in Riverpod memory only — **lost on every app restart**
- No Firestore or local DB behind any screen
- Sample/hardcoded data is shown on Today view, Routines, etc.

#### Scores & Streaks
- Today's score hardcoded to `72 / 100`
- Streak hardcoded to `14 days`, longest `45 days`
- No real calculation logic exists yet

#### Calendar & Logs
- Calendar shows dot indicators for hardcoded sample dates
- Daily log sheet shows hardcoded task/routine data
- Period summary uses static sample numbers

#### Recovery System
- Recovery Required screen shows hardcoded item list
- Not connected to actual overdue/unfinished tasks
- Daily reset logic (auto-carry tasks) does not exist yet

#### Notifications
- All notification settings UI works
- No actual notifications are scheduled or sent

#### Data Export
- Fakes a 2-second loading state, exports nothing

#### Pro Subscription
- UI only (status chip, feature list, access options)
- No payment backend connected

---

## Firebase Architecture Plan

```
Firebase Auth
  ├── Google Sign-in provider
  ├── Email / Password provider
  └── Anonymous (guest mode — "Continue without account")

Firestore Structure
  users/{uid}/
    ├── settings          (document)
    │     ├── tasksPerDay: int
    │     ├── dailyResetHour: int
    │     ├── dailyResetMinute: int
    │     ├── notificationsEnabled: bool
    │     ├── notificationDays: List<int>
    │     ├── notificationStartHour: int
    │     ├── notificationEndHour: int
    │     ├── carryOverBehavior: string
    │     ├── partialCompletion: bool
    │     ├── isPro: bool
    │     └── proValidUntil: timestamp?
    │
    ├── tasks/{taskId}    (collection)
    │     ├── title: string
    │     ├── notes: string?
    │     ├── effort: string (low|medium|high)
    │     ├── status: string (pending|completed|carriedOver|recovered)
    │     ├── addedToday: bool
    │     ├── createdAt: timestamp
    │     ├── completedAt: timestamp?
    │     └── carriedDays: int?
    │
    ├── routines/{routineId}  (collection)
    │     ├── name: string
    │     ├── durationHours: int
    │     ├── durationMinutes: int
    │     ├── plannedStartHour: int?
    │     ├── plannedStartMinute: int?
    │     ├── plannedEndHour: int?
    │     ├── plannedEndMinute: int?
    │     └── createdAt: timestamp
    │
    ├── logs/{YYYY-MM-DD}     (collection — one doc per day)
    │     ├── tasksCompleted: List<taskId>
    │     ├── tasksTotal: int
    │     ├── routinesLogged: List<{id, minutes, startHour, startMin, endHour, endMin}>
    │     ├── routinesTotal: int
    │     ├── score: int  (0–100)
    │     ├── streakDay: bool
    │     └── createdAt: timestamp
    │
    ├── streak            (document)
    │     ├── current: int
    │     ├── longest: int
    │     ├── lastActiveDate: string (YYYY-MM-DD)
    │     ├── isPaused: bool
    │     ├── pauseReason: string?
    │     └── daysRemaining: int?
    │
    └── recovery/{taskId}     (collection)
          ├── originalTaskId: string
          ├── title: string
          ├── effort: string
          ├── originDate: timestamp
          ├── pendingDays: int
          ├── deadline: timestamp
          └── status: string (pending|completed)

Firebase Cloud Messaging (FCM)
  └── Push notifications for task reminders, routine prompts, recovery alerts

Firebase Storage (optional, later)
  └── Data export file delivery
```

---

## Build Order

### Step 1 — Firebase Auth [DONE]
- [x] Create Firebase project at console.firebase.google.com
- [x] Run `flutterfire configure` to link project
- [x] Add `firebase_core`, `firebase_auth`, `google_sign_in` packages
- [x] Implement real Google Sign-in in `account_screen.dart`
- [x] Implement real email/password auth with error messages
- [x] Implement forgot password (`sendPasswordResetEmail`)
- [x] Implement anonymous auth for "Continue without account"
- [x] Gate all app screens behind auth state (redirect to login if signed out)

### Step 2 — Firestore Data Persistence [DONE]
- [x] Add `cloud_firestore` package
- [x] Create Firestore service layer (`lib/core/services/firestore_service.dart`)
- [x] Replace in-memory `TasksNotifier` with Firestore real-time listener
- [x] Replace in-memory `RoutinesNotifier` with Firestore real-time listener
- [x] Sync `UserSettings` to/from Firestore `users/{uid}/settings`
- [x] Handle offline mode (Firestore offline persistence enabled by default)

### Step 3 — Score & Streak Engine [DONE]
- [x] Define scoring formula: Tasks 40pts + Routines 40pts + Consistency 20pts (7-day streak scale)
- [x] `StreakData` model + `StreakNotifier` with Firestore backing (`users/{uid}/meta/streak`)
- [x] `markActiveToday()` called on task complete and routine log
- [x] `scoreProvider` computes live from `todayTasksProvider`, `routinesProvider`, `streakProvider`
- [x] Multi-log routines: `recentLogs: List<RoutineLog>`, history panel, "Log again" flow

### Step 4 — Daily Log System [DONE]
- [x] `DailyLog` model (`DailyLogTask`, `DailyLogRoutine`) with Firestore serialization
- [x] `DailyResetService` — runs on app open if reset time passed; carries over / deletes pending tasks; writes finalized log doc; clears `addedToday` on completed tasks
- [x] Log written to `users/{uid}/logs/{YYYY-MM-DD}` at daily reset
- [x] Calendar screen wired to `loggedDatesProvider` (Firestore dots); today dot from live `scoreProvider`
- [x] Log sheet screen: today = live providers, past dates = Firestore log doc
- [x] Period summary screen: real aggregate stats (active days, avg score, tasks, routines, streak days)
- [x] Navigate to `/recovery` on app open when pending tasks were carried over

### Step 5 — Recovery System [DONE]
- [x] Pending tasks at daily reset → `status = carriedOver`, `carriedDays = 1` (no separate collection needed — uses existing tasks collection)
- [x] `RecoveryRequiredScreen` wired to real `carriedOverTasksProvider`, sorted by urgency, per-item days-remaining badge
- [x] `carriedDays` incremented on each subsequent reset; visual urgency escalates at ≤ 1 day remaining
- [x] 3-day deadline: `carriedDays >= 3` at next reset → task auto-deleted
- [x] `TasksNotifier.completeRecovery()` sets `status = recovered`, fires streak
- [x] `RecoveryFeedbackScreen` "Done" and "Skip" both call `completeRecovery()` before navigating home

### Step 6 — Push Notifications [DONE]
- [x] Add `flutter_local_notifications`, `timezone`, `flutter_timezone` packages
- [x] AndroidManifest: ScheduledNotificationReceiver, ScheduledNotificationBootReceiver, permissions
- [x] `NotificationService` singleton — init (timezone + channels), requestPermission, scheduleOnAppOpen, scheduleTaskReminder, cancelTaskReminder, cancelAll
- [x] 3 channels: tasks_channel (high), routines_channel (default), recovery_channel (high)
- [x] `NotificationService.instance.init()` called in `main()` alongside Firebase init
- [x] "Allow notifications" button in PermissionsScreen calls `requestPermission()`
- [x] `scheduleOnAppOpen()` called from `TodayViewScreen._checkReset()` — reschedules routine reminders + shows immediate alerts for carriedDays ≥ 2
- [x] `scheduleTaskReminder()` called after task create/edit; `cancelTaskReminder()` on edit, delete, complete, and recovery complete
- [x] Respects `notificationsEnabled`, `taskReminders`, `routineReminders`, `recoveryNotifications`, `notificationDays`, `notificationStartHour/EndHour`, `notificationTone`

### Step 7 — Data Export [DONE]
- [x] Add `path_provider: ^2.1.0` and `share_plus: ^10.0.0` packages
- [x] `FirestoreService.allTasks / allRoutines / allLogs / getStreak` — one-shot fetch methods for export
- [x] `DataExportScreen` — real export replacing fake 2-second stub
- [x] CSV: multi-section file (Tasks, Routines, Routine Sessions, Daily Logs, Streak)
- [x] JSON: structured object with same sections, pretty-printed
- [x] File written to temp dir via `path_provider`, shared via `share_plus` share sheet
- [x] Error handled with SnackBar; AppBar styled consistently with rest of app

### Step 8 — Pro Subscription [DONE]
- [x] One-time purchase model (lifetime Pro, product ID: `momentum_pro_lifetime`)
- [x] `in_app_purchase: ^3.0.0` package added
- [x] `PurchaseService` singleton — init, fetchProduct, buy, restore, purchase stream listener
- [x] `FirestoreService.savePro()` — merge-writes `isPro: true` after verified purchase
- [x] `PurchaseService.instance.init(uid)` called from `TodayViewScreen._checkReset()`
- [x] `SubscriptionScreen` — real price from Play Store, Get Pro button, Restore purchase, error SnackBar
- [x] `RecordHistoryScreen` — Last week / Last month / Custom range locked for free users; bottom sheet Pro prompt on tap
- [x] Firestore settings rule updated: allow all writes (isPro protected by purchase flow + client never sends it in normal settings saves)

---

## Notes & Decisions
- Guest (anonymous) users: data is stored in Firestore under their anonymous UID.
  If they later sign up with Google/email, merge anonymous data into real account.
- Offline-first: Firestore offline persistence handles no-internet gracefully.
  The No Internet screen (page 37) is for actions that strictly need connectivity.
- Daily reset runs client-side on app open if last reset was >24h ago.
  A Cloud Function can be added later for server-side reliability.
- Score formula weights are configurable — store in `settings` doc so they
  can be adjusted per user in Task & Points Configuration screen.
