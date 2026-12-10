import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'models/water_log.dart';
import 'providers/auth_provider.dart';
import 'providers/hydration_provider.dart';
import 'providers/profile_provider.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  await Hive.initFlutter();

  final adapter = WaterLogAdapter();
  if (!Hive.isAdapterRegistered(adapter.typeId)) {
    Hive.registerAdapter(adapter);
  }

  await Future.wait<void>([
    Hive.openBox<WaterLog>(HydrationStorageKeys.waterLogsBox),
    Hive.openBox<dynamic>(HydrationStorageKeys.settingsBox),
    Hive.openBox<int>(HydrationStorageKeys.historyBox),
  ]);

  final notificationService = NotificationService();
  await notificationService.init();

  runApp(
    ProviderScope(
      overrides: [
        notificationServiceProvider.overrideWithValue(notificationService),
      ],
      child: const HydroTrackApp(),
    ),
  );
}

class HydroTrackApp extends ConsumerStatefulWidget {
  const HydroTrackApp({
    super.key,
    this.useGoogleFonts = true,
  });

  final bool useGoogleFonts;

  @override
  ConsumerState<HydroTrackApp> createState() => _HydroTrackAppState();
}

class _HydroTrackAppState extends ConsumerState<HydroTrackApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final service = ref.read(notificationServiceProvider);
      final reminders = ref.read(reminderSettingsProvider);
      if (reminders.enabled) {
        await service.requestPermissions();
      }
      if (!mounted) return;
      final hydration = ref.read(hydrationProvider);
      await service.syncReminders(
        settings: reminders,
        goalReachedToday: hydration.isGoalReached,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(profileProvider.select((p) => p.themeMode));
    final isAuthenticated =
        ref.watch(authProvider.select((a) => a.isAuthenticated));

    return MaterialApp(
      title: 'HydroTrack',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(useGoogleFonts: widget.useGoogleFonts),
      darkTheme: AppTheme.darkTheme(useGoogleFonts: widget.useGoogleFonts),
      themeMode: themeMode,
      home: isAuthenticated ? const HomeShell() : const AuthScreen(),
    );
  }
}
