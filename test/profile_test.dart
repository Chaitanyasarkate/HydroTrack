import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:hydrotrack/core/services/notification_service.dart';
import 'package:hydrotrack/main.dart';
import 'package:hydrotrack/models/water_log.dart';
import 'package:hydrotrack/providers/auth_provider.dart';
import 'package:hydrotrack/providers/hydration_provider.dart';
import 'package:hydrotrack/providers/profile_provider.dart';
import 'package:hydrotrack/screens/profile_screen.dart';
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
    settingsBox.put(AuthNotifier.requireAuthKey, false);
    historyBox = _InMemoryBox<int>();
  });

  test('ProfileNotifier persists fields and computes recommendedGoalMl',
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

    expect(container.read(profileProvider).name, 'Hydro User');
    expect(container.read(profileProvider).recommendedGoalMl, 2800);

    final notifier = container.read(profileProvider.notifier);
    await notifier.updateName('Aarav Patel');
    await notifier.updateWeightKg(80);
    await notifier.updateActivityLevel(ActivityLevel.active);
    await notifier.updateClimate(ClimateType.hot);
    await notifier.updateThemeMode(ThemeMode.dark);

    // 80 * 35 (2800) + 650 + 500 = 3950 ml
    final updated = container.read(profileProvider);
    expect(updated.name, 'Aarav Patel');
    expect(updated.initials, 'AP');
    expect(updated.weightKg, 80);
    expect(updated.recommendedGoalMl, 3950);
    expect(updated.themeMode, ThemeMode.dark);

    // Verify persistence on reload from the same Hive settings box
    final reloaded = ProfileNotifier.readFromBox(settingsBox);
    expect(reloaded, updated);
  });

  testWidgets(
      'HomeShell navigates to ProfileScreen on 360x800, edits name, applies recommended goal, and updates theme',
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

    // Switch to Profile tab
    expect(find.text('Profile'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('Hydro User'), findsOneWidget);
    expect(find.text('2800 ml / day'), findsOneWidget);

    // Edit display name
    await tester.tap(find.byTooltip('Edit profile name'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.enterText(find.byType(TextField), 'Maya Rao');
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Maya Rao'), findsOneWidget);
    expect(find.text('MR'), findsOneWidget);

    // Apply recommended goal (2800 ml)
    await tester.ensureVisible(find.text('Apply Goal (2800 ml)'));
    await tester.pump();
    await tester.tap(find.text('Apply Goal (2800 ml)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Daily target: 2800 ml'), findsOneWidget);
    expect(find.text('Recommended Goal Active'), findsOneWidget);

    // Switch theme to Dark
    await tester.ensureVisible(find.text('Dark'));
    await tester.pump();
    await tester.tap(find.text('Dark'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
