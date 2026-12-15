# PPL Tracker — Offline iOS Workout Tracker

A completely offline, dark-navy Flutter iOS application for tracking a fixed 6-day Push / Pull / Legs workout routine with local SQLite persistence (`ppl_tracker.db`).

## Key Features

- **100% Offline**: Zero internet, backend, Firebase, login, subscriptions, or rest timers.
- **Exact 6-Day PPL Routine**: 30 predefined exercises, 80 scheduled weekly working sets, 6 optional drop-set exercises, and a dedicated Sunday rest day.
- **Auto-Saving Exercise Logger**: Decimal weight support, reps (including per-leg for Bulgarian Split Squat), weight measurement types, copy-previous values, and haptic feedback.
- **Optional Drop Sets**: Restricted to the 6 eligible exercises on the final set, stored separately from working sets.
- **History & Analytics**: Color-coded calendar (Push/Pull/Legs/Partial/Rest), full session editing/deletion, `fl_chart` progression graphs, Weekly & Monthly reports, and rule-based progressive overload feedback.
- **Local Backup & Export**: Export JSON or CSV to the iOS Files app and restore/merge JSON backups locally. Database files are excluded from automatic iCloud backup.

## Architecture

```
lib/
├── core/
│   ├── database/database_helper.dart
│   ├── providers/app_providers.dart
│   ├── theme/app_colors.dart, app_theme.dart
│   └── widgets/common_widgets.dart, exercise_thumbnail.dart
├── data/
│   ├── models/enums.dart, exercise.dart, workout_template.dart, workout_session.dart
│   ├── repositories/workout_repository.dart, analytics_repository.dart, backup_repository.dart
│   └── seed/ppl_seed_data.dart
└── features/
    ├── today/today_screen.dart
    ├── workout/daily_workout_screen.dart, exercise_logging_screen.dart, workout_complete_screen.dart
    ├── history/history_screen.dart, session_detail_screen.dart
    ├── progress/progress_screen.dart
    ├── reports/weekly_report_screen.dart, monthly_report_screen.dart
    ├── plan/plan_screen.dart
    ├── exercise_library/exercise_library_screen.dart, exercise_detail_screen.dart
    └── settings/settings_screen.dart
```

## SQLite Database (`ppl_tracker.db`)

Tables with foreign keys, constraints, and indexes:
- `exercises` (30 seeded exercises)
- `workout_templates` (7 weekday templates)
- `workout_template_exercises` (30 prescribed exercise slots = 80 working sets)
- `workout_sessions`
- `session_exercises`
- `workout_sets`
- `drop_sets`
- `app_settings`

## iPhone Build & Installation (macOS + Xcode Required)

> Note: Building and signing an `.ipa` for iOS requires a Mac with Xcode installed.

1. On macOS, run:
   ```bash
   flutter pub get
   cd ios && pod install && cd ..
   ```
2. Open `ios/Runner.xcworkspace` in Xcode.
3. Under **Runner -> Signing & Capabilities**, select your Apple Developer Team and set a unique **Bundle Identifier** (e.g., `com.yourname.ppltracker`).
4. Connect your iPhone via USB (or build an archive for TestFlight) and run:
   ```bash
   flutter build ios --release
   ```
   Or press **Run** in Xcode.

## Verification

```bash
dart format .
flutter analyze
flutter test
```
