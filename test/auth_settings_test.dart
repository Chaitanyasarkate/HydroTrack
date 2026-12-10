import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:hydrotrack/core/services/notification_service.dart';
import 'package:hydrotrack/main.dart';
import 'package:hydrotrack/models/water_log.dart';
import 'package:hydrotrack/providers/app_settings_provider.dart';
import 'package:hydrotrack/providers/auth_provider.dart';
import 'package:hydrotrack/providers/hydration_provider.dart';
import 'package:hydrotrack/screens/app_settings_screen.dart';
import 'package:hydrotrack/screens/auth_screen.dart';
import 'package:material_ui/material_ui.dart';

class _InMemoryBox<T> implements Box<T> {
  final Map<dynamic, T> _store = <dynamic, T>{};

  @override
  T? get(dynamic key, {T? defaultValue}) => _store[key] ?? defaultValue;

  @override
  Future<void> put(dynamic key, T value) async {
    _store[key] = value;
  }

  @override
  Future<void> delete(dynamic key) async {
    _store.remove(key);
  }

  @override
  Future<void> deleteAll(Iterable<dynamic> keys) async {
    for (final key in keys) {
      _store.remove(key);
    }
  }

  @override
  Map<dynamic, T> toMap() => Map<dynamic, T>.from(_store);

  @override
  Iterable<dynamic> get keys => _store.keys;

  @override
  Iterable<T> get values => _store.values;

  @override
  bool get isEmpty => _store.isEmpty;

  @override
  bool get isNotEmpty => _store.isNotEmpty;

  @override
  int get length => _store.length;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _InMemoryBox<WaterLog> logsBox;
  late _InMemoryBox<dynamic> settingsBox;
  late _InMemoryBox<int> historyBox;

  setUp(() {
    logsBox = _InMemoryBox<WaterLog>();
    settingsBox = _InMemoryBox<dynamic>();
    historyBox = _InMemoryBox<int>();
  });

  test('AuthNotifier registers local account, validates credentials, and locks on launch',
      () async {
    final container = ProviderContainer(
      overrides: [
        waterLogsBoxProvider.overrideWithValue(logsBox),
        hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
        hydrationHistoryBoxProvider.overrideWithValue(historyBox),
        notificationServiceProvider.overrideWithValue(NotificationService.noop()),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(authProvider.notifier);
    expect(container.read(authProvider).isAuthenticated, isFalse);
    expect(container.read(authProvider).requireAuthOnLaunch, isTrue);
    expect(container.read(authProvider).isGuest, isTrue);

    await notifier.continueAsGuest();
    expect(container.read(authProvider).isAuthenticated, isTrue);
    expect(container.read(authProvider).isGuest, isTrue);

    await notifier.signOut();
    expect(container.read(authProvider).isAuthenticated, isFalse);

    final badEmail = await notifier.registerLocalAccount(
      email: 'invalid',
      password: 'secret',
    );
    expect(badEmail.success, isFalse);

    final badPass = await notifier.registerLocalAccount(
      email: 'alex@example.com',
      password: '12',
    );
    expect(badPass.success, isFalse);

    final ok = await notifier.registerLocalAccount(
      email: 'Alex@Example.com',
      password: 'pass1234',
      requireOnLaunch: true,
    );
    expect(ok.success, isTrue);
    expect(container.read(authProvider).hasAccount, isTrue);
    expect(container.read(authProvider).isGuest, isFalse);
    expect(container.read(authProvider).email, 'alex@example.com');

    // Simulating cold restart with requireOnLaunch = true
    final coldBootState = AuthNotifier.readInitialState(settingsBox);
    expect(coldBootState.isAuthenticated, isFalse);
    expect(coldBootState.hasAccount, isTrue);

    final wrongLogin = await notifier.signIn(
      email: 'alex@example.com',
      password: 'wrong',
    );
    expect(wrongLogin.success, isFalse);

    final rightLogin = await notifier.signIn(
      email: 'alex@example.com',
      password: 'pass1234',
    );
    expect(rightLogin.success, isTrue);
    expect(container.read(authProvider).isAuthenticated, isTrue);
  });

  test('AppSettingsNotifier persists volume unit and haptic preferences', () async {
    final container = ProviderContainer(
      overrides: [
        waterLogsBoxProvider.overrideWithValue(logsBox),
        hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
        hydrationHistoryBoxProvider.overrideWithValue(historyBox),
        notificationServiceProvider.overrideWithValue(NotificationService.noop()),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(appSettingsProvider.notifier);
    expect(container.read(appSettingsProvider).volumeUnit, VolumeUnit.ml);

    await notifier.updateVolumeUnit(VolumeUnit.oz);
    await notifier.setHapticFeedback(false);

    final reloaded = AppSettingsNotifier.readFromBox(settingsBox);
    expect(reloaded.volumeUnit, VolumeUnit.oz);
    expect(reloaded.hapticFeedbackEnabled, isFalse);
    expect(VolumeUnit.oz.format(250), '8.5 oz');
  });

  testWidgets(
      'App launches on AuthScreen first, enters HomeShell via Guest/Account, and locks/signs back in via Settings',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          waterLogsBoxProvider.overrideWithValue(logsBox),
          hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
          hydrationHistoryBoxProvider.overrideWithValue(historyBox),
          notificationServiceProvider
              .overrideWithValue(NotificationService.noop()),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 9, 10, 0)),
        ],
        child: const HydroTrackApp(useGoogleFonts: false),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // Cold start lands on AuthScreen first
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.text('Create Local Account'), findsOneWidget);
    expect(find.byType(AppSettingsScreen), findsNothing);

    // Continue as Offline Guest into HomeShell
    await tester.ensureVisible(find.text('Continue as Offline Guest'));
    await tester.pump();
    await tester.tap(find.text('Continue as Offline Guest'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(AuthScreen), findsNothing);
    expect(find.text('HydroTrack'), findsOneWidget);

    // Switch to Settings tab
    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AppSettingsScreen), findsOneWidget);
    expect(find.text('App Settings'), findsOneWidget);

    // Open AuthScreen from Settings
    await tester.tap(find.text('Sign In / Create Account'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.text('Create Local Account'), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Maya Rao');
    await tester.enterText(fields.at(1), 'maya@example.com');
    await tester.enterText(fields.at(2), 'water123');
    await tester.pump();

    await tester.ensureVisible(find.text('Create Account & Sign In'));
    await tester.pump();
    await tester.tap(find.text('Create Account & Sign In'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Returned to AppSettingsScreen signed in as maya@example.com
    expect(find.text('Signed in locally as maya@example.com'), findsOneWidget);

    // Sign Out / Lock switches app root to AuthScreen
    await tester.tap(find.text('Sign Out / Lock'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.text('Welcome Back to HydroTrack'), findsOneWidget);

    // Sign back in with saved credentials
    final loginFields = find.byType(TextField);
    await tester.enterText(loginFields.at(0), 'maya@example.com');
    await tester.enterText(loginFields.at(1), 'water123');
    await tester.pump();

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(AuthScreen), findsNothing);
    expect(find.text('HydroTrack'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
