# MOMENTUM

A personal productivity app built with Flutter that helps users build habits through daily tasks, routines, and streak tracking. Features a daily scoring system, recovery mechanics for missed days, and full cloud sync via Firebase.

---

## Tech Stack

| Layer | Technology |
|---|---|
| Framework | Flutter 3.x (Dart ≥ 3.4) |
| State management | Riverpod 2.x |
| Navigation | GoRouter 14.x |
| Auth & database | Firebase Auth + Firestore |
| Local storage | Hive + SharedPreferences |
| Notifications | flutter_local_notifications |
| In-app purchase | in_app_purchase |
| Crash reporting | Firebase Crashlytics |
| Fonts | Google Fonts — Spectral |

---

## Features

### Tasks
- Create one-time tasks with effort level (low / medium / high) and optional reminder
- Carry-over logic: uncompleted tasks roll into recovery on the next reset
- Effort-weighted scoring within the 50-point task bucket

### Routines
- Recurring daily structures with planned start/end times
- Multi-log support — log the same routine more than once a day
- Duration and session history tracked

### Daily Scoring (0–100)
| Bucket | Points | Formula |
|---|---|---|
| Tasks | 50 | Effort-weighted: earned weight / total weight × 50 |
| Routines | 40 | Completed routines / total × 40 |
| Consistency | 10 | `min(streak, 7) / 7 × 10` |

### Streaks
- Increments when daily score ≥ 1 (at least one task or routine completed)
- **Pause mechanics**: if a recovery task expires unresolved, streak is paused with a 3-day countdown
- **Break**: if paused streak reaches 0 days remaining, streak resets to 0
- **Unpause**: completing all pending recovery tasks immediately unpauses the streak

### Recovery System
- Tasks uncompleted at daily reset become recovery tasks (1-day window)
- Recovery tasks expire at the next 2:30 AM reset if not completed
- Expiry triggers streak pause; 3 ignored resets later → streak breaks

### Daily Reset (2:30 AM)
- Runs client-side on app open if the last reset was more than 24 hours ago
- Archives the day's data into a `logs/{YYYY-MM-DD}` Firestore doc
- Carries over pending tasks, updates streak, generates recovery tasks if needed

### Other
- Calendar view with daily log sheets
- Period summaries (week / month / custom)
- Data export as CSV or JSON
- Push notifications (task reminders, routine prompts, recovery alerts)
- Pro subscription (lifetime, via Google Play in-app purchase)
- Account deletion with full data wipe

---

## Project Structure

```
lib/
├── core/
│   ├── models/          # Data models (TaskModel, RoutineModel, StreakData, etc.)
│   ├── providers/       # Riverpod providers (app_providers.dart)
│   ├── router/          # GoRouter config (app_router.dart)
│   ├── services/        # Business logic services
│   │   ├── auth_service.dart
│   │   ├── daily_reset_service.dart
│   │   ├── firestore_service.dart
│   │   ├── hive_service.dart
│   │   ├── notification_service.dart
│   │   ├── purchase_service.dart
│   │   └── sync_service.dart
│   └── theme/           # AppColors, AppTextStyles
│
├── features/
│   ├── about/           # About, Terms, Privacy, What is MOMENTUM, How to use
│   ├── home/            # Today view
│   ├── onboarding/      # Philosophy → Account → Permissions → Concepts → Complete
│   ├── recovery/        # Recovery required, detail, feedback
│   ├── routines/        # List, create, edit, detail
│   ├── settings/        # Account, notifications, subscription, export, delete
│   ├── splash/          # Smart routing on launch
│   ├── states/          # Emergency skip, sick day, streak paused, no internet
│   ├── stats/           # Streaks, scores, calendar, log sheet, period summary, insights
│   └── tasks/           # Create, edit, detail, carry-over
│
└── shared/
    └── widgets/         # AppButton, AppCard, AppTextField, nav bar, shell scaffold
```

---

## Firebase Structure

```
users/{uid}/
├── settings          — user preferences (reset time, notifications, isPro, etc.)
├── tasks/{taskId}    — task documents (title, effort, status, carriedDays, etc.)
├── routines/{id}     — routine documents with schedule
├── logs/{YYYY-MM-DD} — archived daily log (score, tasks, routines, streakDay)
├── streak            — current, longest, isPaused, daysRemaining, pauseReason
└── recovery/{taskId} — pending recovery tasks
```

---

## Getting Started

### Prerequisites

- Flutter SDK `>=3.4.0` — [install guide](https://docs.flutter.dev/get-started/install)
- A Firebase project with **Auth**, **Firestore**, and **Crashlytics** enabled
- Android Studio or Xcode for device/emulator

### 1. Clone and install dependencies

```bash
git clone <repo-url>
cd momentum
flutter pub get
```

### 2. Firebase setup

1. Go to [console.firebase.google.com](https://console.firebase.google.com) and create a project
2. Enable **Authentication** — Google and Email/Password providers
3. Enable **Cloud Firestore** in production mode
4. Download `google-services.json` from Project Settings → Android app
5. Place it at `android/app/google-services.json`
6. For iOS, download `GoogleService-Info.plist` and place it at `ios/Runner/GoogleService-Info.plist`

> These files are in `.gitignore` and must never be committed.

### 3. Run the app

```bash
# Debug
flutter run

# Release (Android)
flutter build apk --release

# Release (Android, one APK per CPU type — install app-arm64-v8a-release.apk on modern phones)
flutter build apk --release --split-per-abi

# Release (App Bundle for Play Store)
flutter build appbundle --release
```

---

## Notifications

Notifications are handled locally via `flutter_local_notifications`. No FCM server key required. The app schedules:

- **Task reminders** — at the time set when creating/editing a task
- **Routine prompts** — based on planned start times
- **Recovery alerts** — triggered on app open when carry-over tasks exist

Notifications respect the user's quiet hours and enabled-days settings.

---

## In-App Purchase

The app uses a single one-time purchase product:

- **Product ID**: `momentum_pro_lifetime`

This must be configured in the Google Play Console (and App Store Connect for iOS) before purchases will work. The `PurchaseService` handles the purchase flow and writes `isPro: true` to Firestore on verified purchase.

---

## Version

Current version: **3.0.0** (`pubspec.yaml`)
