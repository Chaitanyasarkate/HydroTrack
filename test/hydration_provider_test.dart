import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:hydrotrack/core/services/notification_service.dart';
import 'package:hydrotrack/models/water_log.dart';
import 'package:hydrotrack/providers/hydration_provider.dart';

class _SpyNotificationService extends NotificationService {
  _SpyNotificationService() : super.noop();

  int scheduleCallCount = 0;
  int cancelCallCount = 0;
  int? lastStartHour;
  int? lastEndHour;
  int? lastIntervalMinutes;

  @override
  Future<void> scheduleHydrationReminders({
    int startHour = 8,
    int endHour = 22,
    int intervalMinutes = 120,
    DateTime? referenceNow,
  }) async {
    scheduleCallCount++;
    lastStartHour = startHour;
    lastEndHour = endHour;
    lastIntervalMinutes = intervalMinutes;
  }

  @override
  Future<void> cancelAllReminders() async {
    cancelCallCount++;
  }
}

void main() {
  late Directory tempDir;
  late Box<WaterLog> logsBox;
  late Box<dynamic> settingsBox;
  late Box<int> historyBox;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hydrotrack_test_');
    Hive.init(tempDir.path);

    final adapter = WaterLogAdapter();
    if (!Hive.isAdapterRegistered(adapter.typeId)) {
      Hive.registerAdapter(adapter);
    }

    logsBox = await Hive.openBox<WaterLog>(HydrationStorageKeys.waterLogsBox);
    settingsBox = await Hive.openBox<dynamic>(HydrationStorageKeys.settingsBox);
    historyBox = await Hive.openBox<int>(HydrationStorageKeys.historyBox);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  ProviderContainer createContainer({
    required DateTime Function() now,
    NotificationService? notificationService,
  }) {
    return ProviderContainer(
      overrides: [
        waterLogsBoxProvider.overrideWithValue(logsBox),
        hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
        hydrationHistoryBoxProvider.overrideWithValue(historyBox),
        notificationServiceProvider.overrideWithValue(
          notificationService ?? NotificationService.noop(),
        ),
        clockProvider.overrideWithValue(now),
      ],
    );
  }

  group('WaterLog', () {
    test('supports JSON serialization round-trip', () {
      final timestamp = DateTime(2026, 12, 9, 9, 30);
      final log = WaterLog(
        id: 'log_1',
        amountMl: 300,
        beverageType: 'Water',
        timestamp: timestamp,
      );

      final decoded = WaterLog.fromJson(log.toJson());
      expect(decoded, equals(log));
    });

    test('persists and reads cleanly through WaterLogAdapter', () async {
      final log = WaterLog(
        id: 'log_hive_1',
        amountMl: 500,
        beverageType: 'Electrolyte',
        timestamp: DateTime(2026, 12, 9, 14, 15),
      );

      await logsBox.put(log.id, log);
      final restored = logsBox.get(log.id);
      expect(restored, equals(log));
    });
  });

  group('HydrationNotifier & StateNotifierProvider', () {
    test('initializes with default 2500 ml daily goal and zero intake', () {
      final container = createContainer(now: () => DateTime(2026, 12, 9, 8, 0));
      addTearDown(container.dispose);

      final state = container.read(hydrationProvider);
      expect(state.dailyGoalMl, 2500);
      expect(state.currentIntakeMl, 0);
      expect(state.logs, isEmpty);
      expect(state.progress, 0.0);
    });

    test('addWater and undoLastLog update state and Hive persistence', () async {
      final currentNow = DateTime(2026, 12, 9, 10, 0);
      final container = createContainer(now: () => currentNow);
      addTearDown(container.dispose);

      final notifier = container.read(hydrationProvider.notifier);
      await notifier.addWater(250, 'Water');
      await notifier.addWater(350, 'Green Tea');

      var state = container.read(hydrationProvider);
      expect(state.currentIntakeMl, 600);
      expect(state.logs.length, 2);
      expect(state.logs.last.beverageType, 'Green Tea');
      expect(logsBox.length, 2);

      await notifier.undoLastLog();
      state = container.read(hydrationProvider);
      expect(state.currentIntakeMl, 250);
      expect(state.logs.length, 1);
      expect(logsBox.length, 1);

      // Re-create container to verify Hive reload
      final reloadedContainer = createContainer(now: () => currentNow);
      addTearDown(reloadedContainer.dispose);
      final reloadedState = reloadedContainer.read(hydrationProvider);
      expect(reloadedState.currentIntakeMl, 250);
      expect(reloadedState.logs.length, 1);
    });

    test('updateDailyGoal updates state and persists across restarts', () async {
      final currentNow = DateTime(2026, 12, 9, 10, 0);
      final container = createContainer(now: () => currentNow);
      addTearDown(container.dispose);

      await container.read(hydrationProvider.notifier).updateDailyGoal(3200);
      expect(container.read(hydrationProvider).dailyGoalMl, 3200);

      final reloadedContainer = createContainer(now: () => currentNow);
      addTearDown(reloadedContainer.dispose);
      expect(reloadedContainer.read(hydrationProvider).dailyGoalMl, 3200);
    });

    test('archives yesterday total and resets intake on initialization when a new day starts',
        () async {
      final dayOne = DateTime(2026, 12, 9, 21, 0);
      final dayOneContainer = createContainer(now: () => dayOne);
      await dayOneContainer.read(hydrationProvider.notifier).addWater(500, 'Water');
      await dayOneContainer.read(hydrationProvider.notifier).addWater(300, 'Coffee');
      expect(dayOneContainer.read(hydrationProvider).currentIntakeMl, 800);
      dayOneContainer.dispose();

      // Next morning: app initializes on Dec 10
      final dayTwo = DateTime(2026, 12, 10, 7, 30);
      final dayTwoContainer = createContainer(now: () => dayTwo);
      addTearDown(dayTwoContainer.dispose);

      final state = dayTwoContainer.read(hydrationProvider);
      expect(state.currentIntakeMl, 0);
      expect(state.logs, isEmpty);
      expect(state.archivedDailyTotals['2026-12-09'], 800);
      expect(historyBox.get('2026-12-09'), 800);
      expect(logsBox.isEmpty, isTrue);
    });

    test('archives yesterday total and resets intake when addWater is called after midnight',
        () async {
      var simulatedNow = DateTime(2026, 12, 9, 23, 50);
      final container = createContainer(now: () => simulatedNow);
      addTearDown(container.dispose);

      final notifier = container.read(hydrationProvider.notifier);
      await notifier.addWater(1000, 'Water');
      expect(container.read(hydrationProvider).currentIntakeMl, 1000);

      // Clock crosses midnight while app remains in memory
      simulatedNow = DateTime(2026, 12, 10, 0, 5);
      await notifier.addWater(250, 'Water');

      final state = container.read(hydrationProvider);
      expect(state.currentIntakeMl, 250);
      expect(state.logs.length, 1);
      expect(state.logs.first.timestamp, simulatedNow);
      expect(state.archivedDailyTotals['2026-12-09'], 1000);
    });
  });

  group('Smart Hydration Reminders', () {
    test('schedules 2-hour reminders from 8 AM to 10 PM with exact message',
        () async {
      final service = NotificationService.noop();
      await service.init();

      expect(
        NotificationService.reminderBody,
        'Time to hydrate! Log a 250ml glass of water to stay on track.',
      );

      final morningSchedule = service.buildReminderSchedule(
        referenceNow: DateTime(2026, 12, 9, 7, 30),
      );
      expect(
        morningSchedule.map((dt) => dt.hour).toList(),
        [8, 10, 12, 14, 16, 18, 20, 22],
      );
      expect(morningSchedule.every((dt) => dt.day == 9), isTrue);

      final afternoonSchedule = service.buildReminderSchedule(
        referenceNow: DateTime(2026, 12, 9, 15, 0),
      );
      expect(
        afternoonSchedule.map((dt) => (dt.day, dt.hour)).toList(),
        [
          (10, 8),
          (10, 10),
          (10, 12),
          (10, 14),
          (9, 16),
          (9, 18),
          (9, 20),
          (9, 22),
        ],
      );
    });

    test('cancels reminders when daily goal is met and reschedules on new-day reset',
        () async {
      var simulatedNow = DateTime(2026, 12, 9, 9, 0);
      final spy = _SpyNotificationService();
      final container = createContainer(
        now: () => simulatedNow,
        notificationService: spy,
      );
      addTearDown(container.dispose);

      final notifier = container.read(hydrationProvider.notifier);

      await notifier.addWater(1000, 'Water');
      expect(container.read(hydrationProvider).isGoalReached, isFalse);
      expect(spy.cancelCallCount, 0);

      // Reaches 2500/2500 ml -> automatically cancels remaining reminders
      await notifier.addWater(1500, 'Bottle');
      expect(container.read(hydrationProvider).isGoalReached, isTrue);
      expect(spy.cancelCallCount, 1);

      // Undoing last log drops below goal -> reschedules reminders
      await notifier.undoLastLog();
      expect(container.read(hydrationProvider).isGoalReached, isFalse);
      expect(spy.scheduleCallCount, 1);

      // Hitting goal again -> cancels again
      await notifier.addWater(1500, 'Bottle');
      expect(spy.cancelCallCount, 2);

      // Next morning new-day reset -> resets intake & reschedules 8AM-10PM 2h reminders
      simulatedNow = DateTime(2026, 12, 10, 7, 45);
      await notifier.checkNewDayReset();

      expect(container.read(hydrationProvider).currentIntakeMl, 0);
      expect(spy.scheduleCallCount, 2);
      expect(spy.lastStartHour, 8);
      expect(spy.lastEndHour, 22);
      expect(spy.lastIntervalMinutes, 120);
    });

    test('does not reschedule on midnight reset when reminders are disabled',
        () async {
      var simulatedNow = DateTime(2026, 12, 9, 12, 0);
      final spy = _SpyNotificationService();
      final container = createContainer(
        now: () => simulatedNow,
        notificationService: spy,
      );
      addTearDown(container.dispose);

      await container.read(reminderSettingsProvider.notifier).setEnabled(
            enabled: false,
            goalReachedToday: false,
          );
      final scheduleCountBeforeReset = spy.scheduleCallCount;

      simulatedNow = DateTime(2026, 12, 10, 8, 0);
      await container.read(hydrationProvider.notifier).checkNewDayReset();

      expect(spy.scheduleCallCount, scheduleCountBeforeReset);
    });
  });
}
