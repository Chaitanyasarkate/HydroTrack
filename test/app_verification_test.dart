import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:hydrotrack/core/services/notification_service.dart';
import 'package:hydrotrack/core/theme/app_theme.dart';
import 'package:hydrotrack/models/water_log.dart';
import 'package:hydrotrack/providers/hydration_provider.dart';
import 'package:hydrotrack/screens/bottle_view_screen.dart';
import 'package:hydrotrack/screens/dashboard_screen.dart';
import 'package:hydrotrack/screens/home_shell.dart';
import 'package:material_ui/material_ui.dart';

class _SpyNotificationService extends NotificationService {
  _SpyNotificationService() : super.noop();

  int scheduleCallCount = 0;
  int cancelCallCount = 0;

  @override
  Future<void> scheduleHydrationReminders({
    int startHour = 8,
    int endHour = 22,
    int intervalMinutes = 120,
    DateTime? referenceNow,
  }) async {
    scheduleCallCount++;
  }

  @override
  Future<void> cancelAllReminders() async {
    cancelCallCount++;
  }
}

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
  group('1. Hydration Math & State (HydrationNotifier)', () {
    late _InMemoryBox<WaterLog> logsBox;
    late _InMemoryBox<dynamic> settingsBox;
    late _InMemoryBox<int> historyBox;

    setUp(() {
      logsBox = _InMemoryBox<WaterLog>();
      settingsBox = _InMemoryBox<dynamic>();
      historyBox = _InMemoryBox<int>();
    });

    test('logs 250 ml, 500 ml, and 180 ml accurately and updates percentage',
        () async {
      final container = ProviderContainer(
        overrides: [
          waterLogsBoxProvider.overrideWithValue(logsBox),
          hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
          hydrationHistoryBoxProvider.overrideWithValue(historyBox),
          notificationServiceProvider
              .overrideWithValue(NotificationService.noop()),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 9, 9, 0)),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(hydrationProvider.notifier);

      await notifier.addWater(250, 'Water');
      expect(container.read(hydrationProvider).currentIntakeMl, 250);
      expect(
        container.read(hydrationProvider).progress * 100,
        closeTo(10.0, 0.001),
      );

      await notifier.addWater(500, 'Bottle');
      expect(container.read(hydrationProvider).currentIntakeMl, 750);
      expect(
        container.read(hydrationProvider).progress * 100,
        closeTo(30.0, 0.001),
      );

      await notifier.addWater(180, 'Water');
      final state = container.read(hydrationProvider);
      expect(state.currentIntakeMl, 930);
      expect(state.logs.length, 3);
      expect((state.currentIntakeMl / state.dailyGoalMl) * 100,
          closeTo(37.2, 0.001));
      expect(state.progress * 100, closeTo(37.2, 0.001));
    });

    test('undoLastLog reverts entries cleanly and never goes below 0 ml',
        () async {
      final container = ProviderContainer(
        overrides: [
          waterLogsBoxProvider.overrideWithValue(logsBox),
          hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
          hydrationHistoryBoxProvider.overrideWithValue(historyBox),
          notificationServiceProvider
              .overrideWithValue(NotificationService.noop()),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 9, 9, 0)),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(hydrationProvider.notifier);

      await notifier.addWater(250, 'Water');
      await notifier.addWater(500, 'Bottle');
      await notifier.addWater(180, 'Tea');
      expect(container.read(hydrationProvider).currentIntakeMl, 930);

      await notifier.undoLastLog();
      expect(container.read(hydrationProvider).currentIntakeMl, 750);
      expect(container.read(hydrationProvider).logs.length, 2);

      await notifier.undoLastLog();
      expect(container.read(hydrationProvider).currentIntakeMl, 250);
      expect(container.read(hydrationProvider).logs.length, 1);

      await notifier.undoLastLog();
      expect(container.read(hydrationProvider).currentIntakeMl, 0);
      expect(container.read(hydrationProvider).logs, isEmpty);

      // Extra undo call on empty logs must safely remain at 0 ml.
      await notifier.undoLastLog();
      expect(container.read(hydrationProvider).currentIntakeMl, 0);
      expect(container.read(hydrationProvider).logs, isEmpty);
    });
  });

  group('2. Persistence & Midnight Reset (Disk-Backed Hive)', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('hydrotrack_verify_');
      Hive.init(tempDir.path);
      final adapter = WaterLogAdapter();
      if (!Hive.isAdapterRegistered(adapter.typeId)) {
        Hive.registerAdapter(adapter);
      }
    });

    tearDown(() async {
      await Hive.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('persists logs & goal across Hive close and app restart', () async {
      var logsBox =
          await Hive.openBox<WaterLog>(HydrationStorageKeys.waterLogsBox);
      var settingsBox =
          await Hive.openBox<dynamic>(HydrationStorageKeys.settingsBox);
      var historyBox =
          await Hive.openBox<int>(HydrationStorageKeys.historyBox);

      final now = DateTime(2026, 12, 9, 10, 15);
      final firstRun = ProviderContainer(
        overrides: [
          waterLogsBoxProvider.overrideWithValue(logsBox),
          hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
          hydrationHistoryBoxProvider.overrideWithValue(historyBox),
          notificationServiceProvider
              .overrideWithValue(NotificationService.noop()),
          clockProvider.overrideWithValue(() => now),
        ],
      );

      final notifier = firstRun.read(hydrationProvider.notifier);
      await notifier.updateDailyGoal(3000);
      await notifier.addWater(250, 'Water');
      await notifier.addWater(500, 'Sparkling');
      expect(firstRun.read(hydrationProvider).currentIntakeMl, 750);

      firstRun.dispose();
      await Hive.close();

      // Re-open boxes from disk to simulate cold app restart
      logsBox =
          await Hive.openBox<WaterLog>(HydrationStorageKeys.waterLogsBox);
      settingsBox =
          await Hive.openBox<dynamic>(HydrationStorageKeys.settingsBox);
      historyBox = await Hive.openBox<int>(HydrationStorageKeys.historyBox);

      final secondRun = ProviderContainer(
        overrides: [
          waterLogsBoxProvider.overrideWithValue(logsBox),
          hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
          hydrationHistoryBoxProvider.overrideWithValue(historyBox),
          notificationServiceProvider
              .overrideWithValue(NotificationService.noop()),
          clockProvider.overrideWithValue(() => now.add(const Duration(hours: 2))),
        ],
      );
      addTearDown(secondRun.dispose);

      final restored = secondRun.read(hydrationProvider);
      expect(restored.dailyGoalMl, 3000);
      expect(restored.currentIntakeMl, 750);
      expect(restored.logs.length, 2);
      expect(restored.logs.last.beverageType, 'Sparkling');
    });

    test('archives yesterday total and resets intake to 0 on new calendar day',
        () async {
      var logsBox =
          await Hive.openBox<WaterLog>(HydrationStorageKeys.waterLogsBox);
      var settingsBox =
          await Hive.openBox<dynamic>(HydrationStorageKeys.settingsBox);
      var historyBox =
          await Hive.openBox<int>(HydrationStorageKeys.historyBox);

      // Seed yesterday's logs (2026-12-08)
      final yesterday = DateTime(2026, 12, 8, 21, 0);
      final dayOneContainer = ProviderContainer(
        overrides: [
          waterLogsBoxProvider.overrideWithValue(logsBox),
          hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
          hydrationHistoryBoxProvider.overrideWithValue(historyBox),
          notificationServiceProvider
              .overrideWithValue(NotificationService.noop()),
          clockProvider.overrideWithValue(() => yesterday),
        ],
      );
      await dayOneContainer
          .read(hydrationProvider.notifier)
          .addWater(1250, 'Water');
      dayOneContainer.dispose();
      await Hive.close();

      // Restart next morning (2026-12-09)
      logsBox =
          await Hive.openBox<WaterLog>(HydrationStorageKeys.waterLogsBox);
      settingsBox =
          await Hive.openBox<dynamic>(HydrationStorageKeys.settingsBox);
      historyBox = await Hive.openBox<int>(HydrationStorageKeys.historyBox);

      final spy = _SpyNotificationService();
      final today = DateTime(2026, 12, 9, 8, 0);
      final dayTwoContainer = ProviderContainer(
        overrides: [
          waterLogsBoxProvider.overrideWithValue(logsBox),
          hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
          hydrationHistoryBoxProvider.overrideWithValue(historyBox),
          notificationServiceProvider.overrideWithValue(spy),
          clockProvider.overrideWithValue(() => today),
        ],
      );
      addTearDown(dayTwoContainer.dispose);

      // Allow any unawaited init reschedule microtask to finish
      await Future<void>.delayed(Duration.zero);

      final resetState = dayTwoContainer.read(hydrationProvider);
      expect(resetState.currentIntakeMl, 0);
      expect(resetState.logs, isEmpty);
      expect(resetState.archivedDailyTotals['2026-12-08'], 1250);
      expect(historyBox.get('2026-12-08'), 1250);
      expect(spy.scheduleCallCount, 1);
    });
  });

  group('3 & 4. UI Rendering (360x800), Preset/Custom Taps & Notification Cutoff',
      () {
    late _InMemoryBox<WaterLog> logsBox;
    late _InMemoryBox<dynamic> settingsBox;
    late _InMemoryBox<int> historyBox;

    setUp(() {
      logsBox = _InMemoryBox<WaterLog>();
      settingsBox = _InMemoryBox<dynamic>();
      historyBox = _InMemoryBox<int>();
    });

    testWidgets(
        'BottleViewScreen & DashboardScreen render on 360x800 without overflow and update on 250/500/180 ml taps',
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
          child: MaterialApp(
            theme: AppTheme.lightTheme(useGoogleFonts: false),
            home: const HomeShell(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byType(BottleViewScreen), findsOneWidget);
      expect(find.text('0 / 2500 ml'), findsOneWidget);

      Future<void> dismissSnackBars() async {
        final messenger = ScaffoldMessenger.of(
          tester.element(find.byType(BottleViewScreen)),
        );
        messenger.clearSnackBars();
        await tester.pump();
      }

      // Tap 250 ml preset
      await tester.ensureVisible(find.text('+250 ml'));
      await tester.pump();
      await tester.tap(find.text('+250 ml'));
      await tester.pump();
      await dismissSnackBars();
      expect(find.text('250 / 2500 ml'), findsOneWidget);

      // Tap 500 ml preset
      await tester.ensureVisible(find.text('+500 ml'));
      await tester.pump();
      await tester.tap(find.text('+500 ml'));
      await tester.pump();
      await dismissSnackBars();
      expect(find.text('750 / 2500 ml'), findsOneWidget);

      // Open Custom sheet, test '+' increment button, and log 180 ml
      await tester.ensureVisible(find.text('Custom'));
      await tester.pump();
      await tester.tap(find.text('Custom'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pump();
      expect(find.text('Add 350 ml'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '180');
      await tester.pump();
      expect(find.text('Add 180 ml'), findsOneWidget);

      await tester.tap(find.text('Add 180 ml'));
      await tester.pump();
      await dismissSnackBars();

      // 250 + 500 + 180 = 930 ml -> 37%
      expect(find.text('930 / 2500 ml'), findsOneWidget);
      expect(find.text('37%'), findsOneWidget);

      // Switch to DashboardScreen and verify CircularProgressRing & stats
      await tester.tap(find.text('Dashboard'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.text('930 / 2500 ml'), findsWidgets);
      expect(find.text('930 ml'), findsWidgets);
      expect(find.text('37%'), findsWidgets);
      expect(find.text('+180 ml'), findsOneWidget);
      expect(find.text('+500 ml'), findsOneWidget);
      expect(find.text('+250 ml'), findsOneWidget);

      // Automated framework error & overflow check
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets(
        'triggers cancelAllReminders() when currentIntakeMl >= dailyGoalMl',
        (tester) async {
      final spy = _SpyNotificationService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            waterLogsBoxProvider.overrideWithValue(logsBox),
            hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
            hydrationHistoryBoxProvider.overrideWithValue(historyBox),
            notificationServiceProvider.overrideWithValue(spy),
            clockProvider.overrideWithValue(() => DateTime(2026, 12, 9, 12, 0)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(useGoogleFonts: false),
            home: const Scaffold(body: BottleViewScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.ensureVisible(find.text('+750 ml'));
      await tester.pump();

      // 3 * 750 = 2250 ml (< 2500 ml goal) -> no cutoff cancellation yet
      for (int i = 0; i < 3; i++) {
        await tester.tap(find.text('+750 ml'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 350));
      }
      expect(spy.cancelCallCount, 0);

      // 4th * 750 = 3000 ml (>= 2500 ml goal) -> smart cutoff cancels reminders
      await tester.tap(find.text('+750 ml'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('3000 / 2500 ml'), findsOneWidget);
      expect(spy.cancelCallCount, greaterThanOrEqualTo(1));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
