import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:hydrotrack/core/services/notification_service.dart';
import 'package:hydrotrack/main.dart';
import 'package:hydrotrack/models/water_log.dart';
import 'package:hydrotrack/providers/auth_provider.dart';
import 'package:hydrotrack/providers/hydration_provider.dart';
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

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          waterLogsBoxProvider.overrideWithValue(logsBox),
          hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
          hydrationHistoryBoxProvider.overrideWithValue(historyBox),
          notificationServiceProvider
              .overrideWithValue(NotificationService.noop()),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 9, 11, 0)),
        ],
        child: const HydroTrackApp(useGoogleFonts: false),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }

  testWidgets('BottleViewScreen logs intake via QuickAddGrid and supports undo',
      (tester) async {
    await pumpApp(tester);

    expect(find.text('HydroTrack'), findsOneWidget);
    expect(find.text('0 / 2500 ml'), findsOneWidget);

    await tester.ensureVisible(find.text('+250 ml'));
    await tester.tap(find.text('+250 ml'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('250 / 2500 ml'), findsOneWidget);
    expect(find.text('Added +250 ml (Water)'), findsOneWidget);

    await tester.ensureVisible(find.byIcon(Icons.undo_rounded));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.undo_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('0 / 2500 ml'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Goal editor sheet updates daily goal', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.track_changes_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Daily Hydration Goal'), findsOneWidget);
    await tester.tap(find.text('3000 ml'));
    await tester.pump();
    await tester.tap(find.text('Save Daily Goal'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('0 / 3000 ml'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('HomeShell switches to DashboardScreen and shows logged entries',
      (tester) async {
    await pumpApp(tester);

    await tester.ensureVisible(find.text('Tea'));
    await tester.tap(find.text('Tea'));
    await tester.pump();

    await tester.ensureVisible(find.text('+500 ml'));
    await tester.tap(find.text('+500 ml'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('Dashboard'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('20%'), findsWidgets);
    expect(find.text('500 ml'), findsWidgets);
    expect(find.text('Tea'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
      'Reaching 100% goal via UI cancels reminders and reminder sheet toggles cleanly',
      (tester) async {
    final spy = _UiSpyNotificationService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          waterLogsBoxProvider.overrideWithValue(logsBox),
          hydrationSettingsBoxProvider.overrideWithValue(settingsBox),
          hydrationHistoryBoxProvider.overrideWithValue(historyBox),
          notificationServiceProvider.overrideWithValue(spy),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 9, 11, 0)),
        ],
        child: const HydroTrackApp(useGoogleFonts: false),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.ensureVisible(find.text('+750 ml'));
    await tester.pump();
    for (int i = 0; i < 4; i++) {
      await tester.tap(find.text('+750 ml'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
    }

    expect(find.text('3000 / 2500 ml'), findsOneWidget);
    expect(
      find.text('Daily goal reached! Great hydration today.'),
      findsOneWidget,
    );
    expect(spy.cancelCallCount, greaterThanOrEqualTo(1));

    await tester.tap(find.text('Dashboard'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byTooltip('Reminder settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Hydration Reminders'), findsOneWidget);
    expect(find.text('Every 120 min (8 AM – 10 PM)'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Reminders are currently paused'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}

class _UiSpyNotificationService extends NotificationService {
  _UiSpyNotificationService() : super.noop();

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
