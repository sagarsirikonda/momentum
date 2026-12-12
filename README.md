<p align="center">
  <img src="docs/assets/icon.png" width="88" alt="Momentum app icon">
</p>

<h1 align="center">Momentum</h1>

<h3 align="center">Remember what matters. Make room to begin again.</h3>

<p align="center">
  Momentum is a personal task and time-management app that helps people stay connected to their intentions, manage their time, and keep going without turning productivity into pressure.
</p>

<p align="center">
  It is built around a simple idea: <b>missing a day should not mean losing your direction.</b>
</p>

<p align="center">
  <a href="https://sagarsirikonda.github.io/momentum/"><b>Try the live prototype</b></a> ·
  <a href="https://sagarsirikonda.github.io/momentum/#download">Download for Android</a> ·
  <a href="#for-developers">Build from source</a>
</p>

<p align="center">
  <img alt="Platform: Android" src="https://img.shields.io/badge/platform-Android-568BFF?style=flat-square">
  <img alt="Built with Flutter" src="https://img.shields.io/badge/built%20with-Flutter-78A2FF?style=flat-square">
  <img alt="Version 3.0.0" src="https://img.shields.io/badge/version-3.0.0-B5A0FF?style=flat-square">
</p>

---

## Preview

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/assets/screenshots/today.jpg" alt="Today: daily score, suggestions and tasks"><br><b>Today</b><br><sub>Score, suggestions and tasks</sub></td>
    <td align="center" width="25%"><img src="docs/assets/screenshots/tasks.jpg" alt="New task with effort, date and reminder"><br><b>Tasks</b><br><sub>Effort, date and reminder</sub></td>
    <td align="center" width="25%"><img src="docs/assets/screenshots/routines.jpg" alt="Logging a routine inline on Today"><br><b>Routines</b><br><sub>Log time right on Today</sub></td>
    <td align="center" width="25%"><img src="docs/assets/screenshots/calendar.jpg" alt="Calendar shaded by daily score, with a day's details"><br><b>Calendar</b><br><sub>Look back on any day</sub></td>
  </tr>
</table>

<p align="center"><sub>Captured from the interactive prototype, which uses the app's own theme and sample data. <a href="https://sagarsirikonda.github.io/momentum/">Tap through it yourself →</a></sub></p>

---

## Why Momentum?

People rarely struggle because they don't know what they need to do.

They struggle because everyday life gets in the way.

Tasks get postponed. Plans are forgotten. A missed day becomes two, then a week. Eventually, the structure someone built to improve their life becomes one more thing they feel they've failed at.

Traditional task managers are good at storing tasks. Momentum explores a different question:

**How can an app help people remember their intentions, and return to them when they lose momentum?**

Momentum makes commitments visible, makes time more intentional, and turns missed plans into something to reflect on rather than something to feel punished for.

## The philosophy

Momentum is built around three ideas:

**Remember.** Keep the things you meant to do visible, instead of letting them disappear into forgotten lists.

**Reflect.** Understand how you spent your day through tasks, routines, activity records and daily summaries.

**Resume.** When plans are missed, offer a structured way to revisit unfinished commitments and regain momentum.

The goal isn't perfect productivity. It's sustainable follow-through.

---

## What Momentum does

### Tasks: make intentions actionable

Create tasks with notes, an effort level, a reminder, a scheduled date and optional repetition. Reminders can be marked done or snoozed straight from the notification.

Tasks can be completed, revisited or carried forward when unfinished. Their share of the daily score is weighted by effort: a hard task counts three times as much as an easy one.

### Routines: be intentional with your time

Routines represent how you intend to spend your time.

Plan an activity with a target duration, an optional time window and the weekdays it's active. Log time right on Today, including more than one session when needed. Reaching 75% of the goal counts as a full day.

The point is to make the difference between intended time and actual time visible.

### Carry-over: don't let unfinished things disappear

An unfinished task doesn't simply vanish at the end of the day.

Momentum carries it forward for up to three days, with a visible day count. You can bring it into today, move it to another date, or let it go.

That turns a silently growing backlog into a conscious decision.

### Recovery: a way back into action

Missed tasks can lead to small recovery tasks.

Recovery helps you regain momentum through manageable steps, and earns a small score bonus. It isn't a punishment or a judgement of anyone's productivity. If recovery is missed too, your streak is paused before it ever resets.

### Suggested tasks: remember recurring intentions

Repeat templates suggest recurring tasks on their scheduled days.

You can add a suggestion to the day or skip it. A suggestion never becomes a commitment on its own.

### Daily score and consistency

Momentum brings task completion, routine time and consistency into one score out of 100:

| Part | Points | How it's earned |
|---|---|---|
| Tasks | 50 | Share of today's tasks completed, weighted by effort |
| Routines | 40 | Time logged against each routine's goal (75% counts as full) |
| Consistency | 10 | Grows with your streak, up to 7 days, on days with activity |
| Recovery bonus | up to 5 | Completed recovery tasks |

The score is a reflection of the day, not an arbitrary point value attached to every task.

### Calendar and records

Review your activity through the calendar, daily details, period summaries and a year of activity. **Insights** (Pro, unlocked for everyone during the beta; later a one-time purchase) adds your score trend, best days and routine reliability.

The aim is to help you recognise patterns, not just chase a higher number.

---

## How Momentum works

**1. Decide what matters.**
Create tasks and define routines for the things you want to make time for.

**2. Move through your day.**
Use Today as your workspace. Complete tasks and log the time you spend on routines.

**3. Reflect on what happened.**
Review your daily score, calendar and records to see how your plans turned into action.

**4. Return when plans change.**
Unfinished tasks stay visible for a limited carry-over period. Recovery gives you a structured way back in when commitments keep slipping.

Your day closes at **2:30 AM**, not midnight, so late nights still count as today.

---

## Designed around people, not perfect schedules

Momentum doesn't assume every day will go to plan.

A task can be missed. A routine can take less time than expected. A person can lose consistency and come back later.

These are normal parts of being human.

Momentum makes those moments visible and manageable, without turning them into a reason to abandon the whole system.

**Momentum is about continuing, not being perfect.**

---

## Try it

- **In your browser:** the [showcase site](https://sagarsirikonda.github.io/momentum/) has an interactive prototype of the app. Tick tasks, log a routine, add a task and browse the calendar, with no install. Nothing you do there is saved.
- **On your phone:** download the APK from the [latest release](https://github.com/sagarsirikonda/momentum/releases/latest). Most phones need `app-arm64-v8a-release.apk`. You can start with **Continue without account**, or sign in with Google or email to back up and sync.

## Project status

Momentum is under active development. Version **3.0.0** is the current build.

The screenshots and prototype reflect the app at the time they were made. Features, screens and implementation details may change.

---

## For developers

### Technology

| Layer | Technology |
|---|---|
| Framework | Flutter (Dart ≥ 3.4) |
| State management | Riverpod |
| Navigation | GoRouter |
| Auth & cloud sync | Firebase Auth (Google, email) + Cloud Firestore |
| Local storage | Hive + SharedPreferences |
| Notifications | flutter_local_notifications (with Done / Snooze actions) |
| In-app purchase | in_app_purchase (one-time `momentum_pro_lifetime`) |
| Crash reporting | Firebase Crashlytics |
| Design | Custom dark theme (`lib/core/theme`): DM Sans, Spectral for the wordmark |
| Showcase site | Plain HTML, CSS and JS in [`docs/`](docs/), served by GitHub Pages |

### Project structure

```
lib/
├── core/
│   ├── models/      # TaskModel, RoutineModel, StreakData, …
│   ├── providers/   # Riverpod providers, including the score
│   ├── router/      # GoRouter config
│   ├── services/    # auth, daily reset, Firestore, Hive, notifications, purchase, sync
│   └── theme/       # AppColors, AppTextStyles, AppTheme
├── features/        # about, checkin, home (Today), onboarding, recovery,
│                    # routines, settings, splash, states, stats, tasks
└── shared/widgets/  # buttons, cards, inputs, nav bar
docs/                # showcase site + interactive prototype (GitHub Pages)
```

### Getting started

**Prerequisites:** the Flutter SDK, a Firebase project with Auth, Firestore and Crashlytics enabled, and an Android device or emulator.

```bash
git clone https://github.com/sagarsirikonda/momentum.git
cd momentum
flutter pub get
```

**Firebase setup**

1. Create a project at [console.firebase.google.com](https://console.firebase.google.com).
2. Enable **Authentication** with the Google and Email/Password providers.
3. Enable **Cloud Firestore**.
4. Download `google-services.json` for the Android app and place it at `android/app/google-services.json`.

> `google-services.json` is in `.gitignore` and must never be committed.

**Run and build**

```bash
flutter run                                   # debug
flutter build apk --release --split-per-abi   # one APK per CPU type
flutter build appbundle --release             # Play Store bundle
```

The Pro purchase needs the `momentum_pro_lifetime` product set up in the Google Play Console.

### Showcase site

The site in [`docs/`](docs/) is static and needs no build step. To preview it locally:

```bash
python -m http.server 8765 --directory docs
```

Then open `http://localhost:8765`. GitHub Pages serves it from the `main` branch, `/docs` folder.

---

## Project vision

Momentum is an exploration of a more human approach to productivity software.

It's built on the belief that people need more than a place to store tasks. They need a way to remember what matters, understand how their time is spent, and return to their intentions when life interrupts.

<p align="center"><b>Remember. Reflect. Resume.</b></p>
