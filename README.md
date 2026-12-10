# AquaFlow

**Stay Hydrated. Stay Healthy.**

AquaFlow is a completely offline, privacy-first Water Intake Logger & Hydration Tracker mobile app built with Flutter, Dart, and Material Design 3. No backend, API keys, authentication, or internet connection are required.

---

## Features

- **Animated Splash & Onboarding**: Animated water droplet logo, personalized greeting, editable daily goal (default `2,000 ml`), unit selection (`ml` / `oz`), waking hours, and reminder interval setup.
- **Interactive Water Bottle Dashboard**: Custom-painted liquid bottle (`CustomPainter`) with dual-layer animated waves, rising bubbles, smooth level transitions, progress percentage, remaining/over-goal metrics, motivational messages, and a goal-reached celebration overlay.
- **Quick & Custom Intake Logging**: One-tap quick-add presets (`Small Cup 150 ml`, `Glass 250 ml`, `Bottle 500 ml`, `Large Bottle 750 ml`), custom amount bottom sheet, edit/delete actions, and instant `UNDO` SnackBar recovery.
- **Hydration Analytics (`Statistics`)**: Circular daily progress indicator, 7-day bar chart & 30-day trend chart powered by `fl_chart`, average daily intake, goal completion rate, current & longest streaks, and an interactive monthly calendar.
- **Date-Grouped History (`History`)**: Chronological records grouped by date with container icons, timestamps, date-picker browsing, and inline edit/delete with undo.
- **Smart Waking-Hours Reminders**: Local push notifications via `flutter_local_notifications` scheduled strictly between wake-up and bedtime. Automatically pauses remaining daily reminders once the goal is reached and schedules tomorrow's reminders.
- **Offline Typography & Themes**: Locally bundled `Poppins` font assets (`assets/google_fonts/`) with Light, Dark, and System theme modes (`#6366F1` primary, `#818CF8` secondary, `#F8FAFC` light / `#0F172A` dark backgrounds).

---

## Architecture & Folder Structure

```text
lib/
├── main.dart
├── app.dart
├── core/
│   ├── constants/
│   │   ├── app_colors.dart
│   │   ├── app_constants.dart
│   │   └── app_strings.dart
│   ├── theme/
│   │   └── app_theme.dart
│   └── utils/
│       ├── app_date_utils.dart
│       ├── hydration_calculator.dart
│       └── unit_converter.dart
├── models/
│   ├── user_settings.dart
│   └── water_entry.dart
├── providers/
│   ├── hydration_provider.dart
│   ├── settings_provider.dart
│   └── theme_provider.dart
├── services/
│   ├── notification_service.dart
│   └── storage_service.dart
├── screens/
│   ├── splash_screen.dart
│   ├── onboarding_screen.dart
│   ├── main_navigation_screen.dart
│   ├── home_screen.dart
│   ├── statistics_screen.dart
│   ├── history_screen.dart
│   └── settings_screen.dart
└── widgets/
    ├── add_edit_water_sheet.dart
    ├── animated_water_bottle.dart
    ├── bottom_navigation.dart
    ├── celebration_overlay.dart
    ├── container_icon.dart
    ├── hydration_chart.dart
    ├── hydration_progress.dart
    ├── quick_add_button.dart
    ├── water_droplet_logo.dart
    └── water_wave_painter.dart
```

---

## Platform Notification Notes

- **Battery-Friendly Scheduling**: AquaFlow uses `AndroidScheduleMode.inexactAllowWhileIdle` so unnecessary exact-alarm permissions (`SCHEDULE_EXACT_ALARM`) are not requested.
- **Android 13+**: Requests `POST_NOTIFICATIONS` at runtime and includes `RECEIVE_BOOT_COMPLETED` receivers so scheduled reminders persist across device reboots. OEM battery savers may slightly shift or defer background alarms during Doze mode.
- **iOS**: Enforces a system cap of 64 pending local notifications; AquaFlow schedules the next upcoming waking-hour slots up to 24 reminders ahead.

---

## Getting Started

1. **Install dependencies**:
   ```bash
   flutter pub get
   ```
2. **Run code formatting, static analysis, and tests**:
   ```bash
   dart format .
   flutter analyze
   flutter test
   ```
3. **Run on an Android emulator or device**:
   ```bash
   flutter devices
   flutter run
   ```
4. **Build a Debug APK**:
   ```bash
   flutter build apk --debug
   ```
