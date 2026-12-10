# HydroTrack

**A simple, 100% offline water tracker app for Android and iPhone.**

HydroTrack helps you track how much water you drink every day, see your daily progress on an animated water bottle, calculate your ideal hydration goal, and get gentle drink reminders — **without needing the internet, a backend server, or cloud tracking**. All your data stays safely on your own phone.

---

## Download & Install (Ready-to-Use App Files)

You do not need to write any code or build the project if you just want to use the app. Download the file for your phone from the [`releases/`](releases/) folder:

| Platform | File | Size | Direct Download |
| :--- | :--- | :--- | :--- |
| **Android** | `HydroTrack.apk` | ~51.6 MB | [Download HydroTrack.apk](https://github.com/Chaitanyasarkate/aquaflow/raw/main/releases/HydroTrack.apk) |
| **iPhone (iOS)** | `HydroTrack.ipa` | ~7.5 MB | [Download HydroTrack.ipa](https://github.com/Chaitanyasarkate/aquaflow/raw/main/releases/HydroTrack.ipa) |

> **Tip:** You can also build a fresh iOS `.ipa` anytime from the **Actions** tab using [`.github/workflows/ios_build.yml`](.github/workflows/ios_build.yml).

---

### How to Install on Android
1. Download [`HydroTrack.apk`](https://github.com/Chaitanyasarkate/aquaflow/raw/main/releases/HydroTrack.apk) on your Android phone.
2. Tap the downloaded `.apk` file.
3. If your phone asks for permission, allow **Install unknown apps** for your browser or file manager.
4. Tap **Install** and open **HydroTrack**.

---

### How to Install on iPhone (Using Windows or Mac)
Because Apple does not allow installing `.ipa` files directly from Safari, you can install `HydroTrack.ipa` using **Sideloadly** (free, works on Windows & Mac, no paid Apple Developer account needed):

1. Download [`HydroTrack.ipa`](https://github.com/Chaitanyasarkate/aquaflow/raw/main/releases/HydroTrack.ipa) to your computer.
2. On Windows, install classic **iTunes** (from Apple's website, not Microsoft Store) and **Sideloadly** (`sideloadly.io`).
3. Connect your iPhone to your computer with a USB cable and tap **Trust This Computer** on your iPhone.
4. On your iPhone, turn on **Settings → Privacy & Security → Developer Mode** (iOS 16+), then restart if asked.
5. Open **Sideloadly**, select your iPhone, drag in `HydroTrack.ipa`, enter your Apple ID, and click **Start**.
6. Once done, open **Settings → General → VPN & Device Management** on your iPhone, tap your Apple ID under **Developer App**, and tap **Trust**.
7. Open **HydroTrack** from your Home Screen.

> **Note:** With a free Apple ID, iOS asks you to refresh the app in Sideloadly once every 7 days (your saved logs and profile stay safe when you refresh without deleting the app).

---

## What You Can Do in HydroTrack

### 1. Local Sign In / Guest Mode (First Screen)
- Every time you open the app (unless turned off in Settings), it starts on a clean **Authentication** screen.
- **Create Local Account:** Save your name, email, and password locally on your phone (stored offline with Hive).
- **Sign In:** Unlock the app using your saved local credentials.
- **Continue as Offline Guest:** Jump straight into the app without creating an account.

### 2. Interactive Water Bottle (`Bottle` Tab)
- Watch the animated liquid bottle fill up with smooth waves as you drink throughout the day.
- Tap quick-add buttons (`+150 ml Sip`, `+250 ml Glass`, `+350 ml Mug`, `+500 ml Bottle`, `+750 ml Large`, or a **Custom** amount).
- Pick your drink type (**Water**, **Sparkling**, **Tea**, **Coffee**, **Juice**).
- Made a mistake? Tap **Undo** right away from the top bar or popup message.
- Adjust your daily target anytime using the goal button in the top-right corner.

### 3. Daily Stats & History (`Dashboard` Tab)
- View your completion percentage inside a smooth circular progress ring.
- See a **7-day hydration chart** to track how consistent you have been this week.
- Review or remove today's logged drinks.
- Open **Reminder Settings** to customize when and how often the app reminds you to drink water.

### 4. Personal Profile & Goal Calculator (`Profile` Tab)
- Edit your display name and see your total hydration summary.
- Use the built-in **Daily Goal Calculator** based on your **weight (kg)**, **activity level**, and **weather/climate**, then apply the recommended goal in one tap.
- Switch between **Light**, **Dark**, and **System** themes.
- Reset today's intake logs if you want a fresh start.

### 5. App Settings (`Settings` Tab)
- Switch measurement units between **Milliliters (`ml`)** and **Fluid Ounces (`oz`)**.
- Toggle **Require Sign-In on Launch** or tap **Sign Out / Lock** to return to the authentication screen.
- Manage **Haptic Feedback**, **Quick Hydration Tips**, reminder schedules, or clear saved local data.

---

## How Offline Storage & Reminders Work

- **100% Offline Database:** Uses **Hive** (`water_logs_box`, `hydration_settings_box`, `hydration_history_box`) so all logs, profiles, settings, and local login info stay on your device.
- **Automatic Midnight Reset:** When a new day starts, yesterday's total is archived into your 7-day history and today's bottle resets to `0`.
- **Smart Reminders:** Uses `flutter_local_notifications` and timezone-aware scheduling within your waking hours (`8 AM – 10 PM` by default). Once you hit **100% of your daily goal**, remaining reminders for today pause automatically.
- **Offline Fonts:** `Poppins` font files are bundled inside `assets/google_fonts/` so the app looks crisp even in Airplane Mode.

---

## Project Structure

```text
aquaflow/
├── .github/workflows/
│   └── ios_build.yml                  # Cloud workflow to build unsigned HydroTrack.ipa
├── releases/
│   ├── HydroTrack.apk                 # Ready-to-install Android APK
│   └── HydroTrack.ipa                 # Ready-to-install iOS IPA (unsigned for sideloading)
├── assets/google_fonts/               # Bundled offline Poppins font files
├── lib/
│   ├── main.dart                      # App startup, Hive init, theme & Auth launch gate
│   ├── core/
│   │   ├── services/
│   │   │   └── notification_service.dart
│   │   └── theme/
│   │       └── app_theme.dart
│   ├── models/
│   │   └── water_log.dart             # WaterLog model & Hive TypeAdapter
│   ├── providers/
│   │   ├── app_settings_provider.dart # ml/oz units, haptics, quick tips
│   │   ├── auth_provider.dart         # Local offline auth & lock-on-launch
│   │   ├── hydration_provider.dart    # Logs, goals, streaks, midnight rollover
│   │   └── profile_provider.dart      # Name, weight/activity/climate calculator, theme
│   └── screens/
│       ├── auth_screen.dart
│       ├── home_shell.dart            # 4-tab navigation (Bottle, Dashboard, Profile, Settings)
│       ├── bottle_view_screen.dart
│       ├── dashboard_screen.dart
│       ├── profile_screen.dart
│       ├── app_settings_screen.dart
│       └── widgets/
│           ├── animated_water_bottle.dart
│           ├── circular_progress_ring.dart
│           └── quick_add_grid.dart
└── test/                              # Unit & widget verification suites
    ├── app_verification_test.dart
    ├── auth_settings_test.dart
    ├── hydration_provider_test.dart
    ├── hydrotrack_ui_test.dart
    └── profile_test.dart
```

---

## For Developers (Build & Test Locally)

1. **Install dependencies:**
   ```bash
   flutter pub get
   ```
2. **Run static analysis and tests:**
   ```bash
   flutter analyze
   flutter test
   ```
3. **Run on a connected Android phone or emulator:**
   ```bash
   flutter run
   ```
4. **Build Android Release APK:**
   ```bash
   flutter build apk --release
   ```
5. **Build iOS App (on macOS with Xcode):**
   ```bash
   flutter build ios --release
   ```
