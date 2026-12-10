import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../core/services/notification_service.dart';
import '../models/water_log.dart';

/// Hive box and key constants used by HydroTrack hydration persistence.
abstract final class HydrationStorageKeys {
  static const String waterLogsBox = 'water_logs_box';
  static const String settingsBox = 'hydration_settings_box';
  static const String historyBox = 'hydration_history_box';

  static const String dailyGoalKey = 'daily_goal_ml';
  static const String lastSavedDateKey = 'last_saved_date';
}

/// Immutable state representing today's hydration progress and daily goal.
class HydrationState {
  const HydrationState({
    this.dailyGoalMl = defaultDailyGoalMl,
    this.currentIntakeMl = 0,
    this.logs = const <WaterLog>[],
    this.archivedDailyTotals = const <String, int>{},
  });

  static const int defaultDailyGoalMl = 2500;

  final int dailyGoalMl;
  final int currentIntakeMl;
  final List<WaterLog> logs;

  /// Archived daily totals keyed by ISO-8601 calendar date (`YYYY-MM-DD`).
  final Map<String, int> archivedDailyTotals;

  double get progress {
    if (dailyGoalMl <= 0) return 0.0;
    return (currentIntakeMl / dailyGoalMl).clamp(0.0, 1.0);
  }

  int get remainingMl {
    final remaining = dailyGoalMl - currentIntakeMl;
    return remaining > 0 ? remaining : 0;
  }

  bool get isGoalReached => currentIntakeMl >= dailyGoalMl;

  HydrationState copyWith({
    int? dailyGoalMl,
    int? currentIntakeMl,
    List<WaterLog>? logs,
    Map<String, int>? archivedDailyTotals,
  }) {
    return HydrationState(
      dailyGoalMl: dailyGoalMl ?? this.dailyGoalMl,
      currentIntakeMl: currentIntakeMl ?? this.currentIntakeMl,
      logs: logs ?? this.logs,
      archivedDailyTotals: archivedDailyTotals ?? this.archivedDailyTotals,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HydrationState) return false;
    if (other.dailyGoalMl != dailyGoalMl ||
        other.currentIntakeMl != currentIntakeMl ||
        other.logs.length != logs.length ||
        other.archivedDailyTotals.length != archivedDailyTotals.length) {
      return false;
    }
    for (int i = 0; i < logs.length; i++) {
      if (other.logs[i] != logs[i]) return false;
    }
    for (final entry in archivedDailyTotals.entries) {
      if (other.archivedDailyTotals[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        dailyGoalMl,
        currentIntakeMl,
        Object.hashAll(logs),
        Object.hashAllUnordered(
          archivedDailyTotals.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

/// Manages daily hydration logs, goal settings, automatic midnight resets,
/// and smart reminder cancellation/rescheduling.
class HydrationNotifier extends StateNotifier<HydrationState> {
  HydrationNotifier({
    required this._logsBox,
    required this._settingsBox,
    required this._historyBox,
    NotificationService? notificationService,
    this._now = DateTime.now,
  })  : _notificationService =
            notificationService ?? NotificationService.noop(),
        super(const HydrationState()) {
    _initialize();
  }

  final Box<WaterLog> _logsBox;
  final Box<dynamic> _settingsBox;
  final Box<int> _historyBox;
  final NotificationService _notificationService;
  final DateTime Function() _now;

  int _idSequence = 0;

  void _initialize() {
    final currentNow = _now();
    final savedGoal = _settingsBox.get(
      HydrationStorageKeys.dailyGoalKey,
      defaultValue: HydrationState.defaultDailyGoalMl,
    );
    final dailyGoalMl = savedGoal is int && savedGoal > 0
        ? savedGoal
        : HydrationState.defaultDailyGoalMl;

    final didResetForNewDay =
        _syncDayState(currentNow: currentNow, dailyGoalMl: dailyGoalMl);

    if (didResetForNewDay) {
      unawaited(_rescheduleRemindersIfEnabled(currentNow));
    }
  }

  /// Checks whether the calendar day has changed since the last saved date.
  /// If a new day has started, archives yesterday's total, resets today's
  /// intake, and reschedules the 2-hour reminders for the new day.
  Future<void> checkNewDayReset() async {
    final currentNow = _now();
    final lastSavedDate = _readLastSavedDate();
    if (lastSavedDate != null && _isNewCalendarDay(lastSavedDate, currentNow)) {
      await _archiveAndResetForNewDay(currentNow);
    }
  }

  /// Adds a water/beverage intake log for today.
  ///
  /// - Automatically archives and resets if a new day has started.
  /// - Cancels all remaining hydration reminders for the rest of the day once
  ///   [HydrationState.currentIntakeMl] reaches or exceeds
  ///   [HydrationState.dailyGoalMl].
  Future<void> addWater(int ml, String type) async {
    if (ml <= 0) return;

    final currentNow = _now();
    final lastSavedDate = _readLastSavedDate();
    if (lastSavedDate != null && _isNewCalendarDay(lastSavedDate, currentNow)) {
      await _archiveAndResetForNewDay(currentNow);
    }

    final trimmedType = type.trim();
    final log = WaterLog(
      id: '${currentNow.microsecondsSinceEpoch}_${_idSequence++}',
      amountMl: ml,
      beverageType: trimmedType.isEmpty ? 'Water' : trimmedType,
      timestamp: currentNow,
    );

    final updatedLogs =
        List<WaterLog>.unmodifiable(<WaterLog>[...state.logs, log]);
    state = state.copyWith(
      currentIntakeMl: state.currentIntakeMl + log.amountMl,
      logs: updatedLogs,
    );

    await _logsBox.put(log.id, log);
    await _settingsBox.put(
      HydrationStorageKeys.lastSavedDateKey,
      _formatDateKey(currentNow),
    );

    if (state.currentIntakeMl >= state.dailyGoalMl) {
      await _notificationService.cancelAllReminders();
    }
  }

  /// Removes the most recent log from today and subtracts its volume.
  /// If doing so drops intake back below the daily goal, reminders resume.
  Future<void> undoLastLog() async {
    await checkNewDayReset();
    if (state.logs.isEmpty) return;

    final wasGoalReached = state.isGoalReached;
    final lastLog = state.logs.last;
    final updatedLogs = List<WaterLog>.unmodifiable(
      state.logs.sublist(0, state.logs.length - 1),
    );
    final updatedIntake =
        (state.currentIntakeMl - lastLog.amountMl).clamp(0, 1 << 30);

    state = state.copyWith(
      currentIntakeMl: updatedIntake,
      logs: updatedLogs,
    );

    await _logsBox.delete(lastLog.id);

    if (state.currentIntakeMl >= state.dailyGoalMl) {
      await _notificationService.cancelAllReminders();
    } else if (wasGoalReached && !state.isGoalReached) {
      await _rescheduleRemindersIfEnabled(_now());
    }
  }

  /// Updates and persists the user's daily hydration goal in milliliters,
  /// cancelling or rescheduling reminders if completion status changes.
  Future<void> updateDailyGoal(int newGoal) async {
    if (newGoal <= 0) return;

    final wasGoalReached = state.isGoalReached;
    state = state.copyWith(dailyGoalMl: newGoal);
    await _settingsBox.put(HydrationStorageKeys.dailyGoalKey, newGoal);

    if (state.currentIntakeMl >= state.dailyGoalMl) {
      await _notificationService.cancelAllReminders();
    } else if (wasGoalReached && !state.isGoalReached) {
      await _rescheduleRemindersIfEnabled(_now());
    }
  }

  /// Clears all logs recorded today and resets today's intake back to 0 ml.
  Future<void> resetTodayLogs() async {
    final keysToDelete = state.logs.map((log) => log.id).toList();
    state = state.copyWith(
      currentIntakeMl: 0,
      logs: const <WaterLog>[],
    );
    if (keysToDelete.isNotEmpty) {
      await _logsBox.deleteAll(keysToDelete);
    }
    await _rescheduleRemindersIfEnabled(_now());
  }

  /// Clears all hydration logs, archived history, and resets goal to default.
  Future<void> clearAllHydrationData() async {
    final logKeys = _logsBox.keys.toList();
    if (logKeys.isNotEmpty) {
      await _logsBox.deleteAll(logKeys);
    }
    final historyKeys = _historyBox.keys.toList();
    if (historyKeys.isNotEmpty) {
      await _historyBox.deleteAll(historyKeys);
    }
    await _settingsBox.put(
      HydrationStorageKeys.dailyGoalKey,
      HydrationState.defaultDailyGoalMl,
    );
    await _settingsBox.put(
      HydrationStorageKeys.lastSavedDateKey,
      _formatDateKey(_now()),
    );
    state = const HydrationState();
    await _rescheduleRemindersIfEnabled(_now());
  }

  bool _syncDayState({
    required DateTime currentNow,
    required int dailyGoalMl,
  }) {
    final lastSavedDate = _readLastSavedDate();
    final isNewDay =
        lastSavedDate != null && _isNewCalendarDay(lastSavedDate, currentNow);

    final allEntries = _logsBox.toMap();
    final todayLogs = <WaterLog>[];
    final staleTotalsByDate = <String, int>{};
    final staleKeys = <dynamic>[];

    for (final entry in allEntries.entries) {
      final log = entry.value;
      if (!isNewDay && _isSameCalendarDay(log.timestamp, currentNow)) {
        todayLogs.add(log);
      } else {
        final dateKey = _formatDateKey(log.timestamp);
        staleTotalsByDate[dateKey] =
            (staleTotalsByDate[dateKey] ?? 0) + log.amountMl;
        staleKeys.add(entry.key);
      }
    }

    if (isNewDay) {
      final lastDateKey = _formatDateKey(lastSavedDate);
      staleTotalsByDate.putIfAbsent(lastDateKey, () => 0);
    }

    if (staleTotalsByDate.isNotEmpty) {
      for (final entry in staleTotalsByDate.entries) {
        final existing = _historyBox.get(entry.key) ?? 0;
        _historyBox.put(entry.key, existing + entry.value);
      }
    }

    if (staleKeys.isNotEmpty) {
      _logsBox.deleteAll(staleKeys);
    }

    if (lastSavedDate == null || isNewDay) {
      _settingsBox.put(
        HydrationStorageKeys.lastSavedDateKey,
        _formatDateKey(currentNow),
      );
    }

    todayLogs.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final currentIntakeMl =
        todayLogs.fold<int>(0, (sum, log) => sum + log.amountMl);

    state = HydrationState(
      dailyGoalMl: dailyGoalMl,
      currentIntakeMl: isNewDay ? 0 : currentIntakeMl,
      logs: isNewDay
          ? const <WaterLog>[]
          : List<WaterLog>.unmodifiable(todayLogs),
      archivedDailyTotals: _readArchivedHistory(),
    );

    return isNewDay;
  }

  Future<void> _archiveAndResetForNewDay(DateTime currentNow) async {
    final lastSavedDate = _readLastSavedDate();
    final allEntries = _logsBox.toMap();
    final totalsByDate = <String, int>{};
    final keysToDelete = <dynamic>[];

    for (final entry in allEntries.entries) {
      final log = entry.value;
      if (!_isSameCalendarDay(log.timestamp, currentNow)) {
        final key = _formatDateKey(log.timestamp);
        totalsByDate[key] = (totalsByDate[key] ?? 0) + log.amountMl;
        keysToDelete.add(entry.key);
      }
    }

    if (lastSavedDate != null) {
      final lastDateKey = _formatDateKey(lastSavedDate);
      totalsByDate.putIfAbsent(lastDateKey, () => state.currentIntakeMl);
    }

    for (final entry in totalsByDate.entries) {
      final existing = _historyBox.get(entry.key) ?? 0;
      await _historyBox.put(entry.key, existing + entry.value);
    }

    if (keysToDelete.isNotEmpty) {
      await _logsBox.deleteAll(keysToDelete);
    }

    await _settingsBox.put(
      HydrationStorageKeys.lastSavedDateKey,
      _formatDateKey(currentNow),
    );

    state = state.copyWith(
      currentIntakeMl: 0,
      logs: const <WaterLog>[],
      archivedDailyTotals: _readArchivedHistory(),
    );

    await _rescheduleRemindersIfEnabled(currentNow);
  }

  Future<void> _rescheduleRemindersIfEnabled(DateTime referenceNow) async {
    final settings = ReminderSettingsNotifier.readFromBox(_settingsBox);
    if (!settings.enabled || state.isGoalReached) {
      return;
    }
    await _notificationService.scheduleHydrationReminders(
      startHour: settings.startHour,
      endHour: settings.endHour,
      intervalMinutes: settings.intervalMinutes,
      referenceNow: referenceNow,
    );
  }

  DateTime? _readLastSavedDate() {
    final raw = _settingsBox.get(HydrationStorageKeys.lastSavedDateKey);
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw);
    }
    return null;
  }

  Map<String, int> _readArchivedHistory() {
    final result = <String, int>{};
    for (final key in _historyBox.keys) {
      final value = _historyBox.get(key);
      if (value != null) {
        result[key.toString()] = value;
      }
    }
    return Map<String, int>.unmodifiable(result);
  }

  bool _isNewCalendarDay(DateTime lastSaved, DateTime now) {
    return now.day != lastSaved.day ||
        now.month != lastSaved.month ||
        now.year != lastSaved.year;
  }

  bool _isSameCalendarDay(DateTime a, DateTime b) {
    return a.day == b.day && a.month == b.month && a.year == b.year;
  }

  String _formatDateKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }
}

final waterLogsBoxProvider = Provider<Box<WaterLog>>(
  (ref) => Hive.box<WaterLog>(HydrationStorageKeys.waterLogsBox),
);

final hydrationSettingsBoxProvider = Provider<Box<dynamic>>(
  (ref) => Hive.box<dynamic>(HydrationStorageKeys.settingsBox),
);

final hydrationHistoryBoxProvider = Provider<Box<int>>(
  (ref) => Hive.box<int>(HydrationStorageKeys.historyBox),
);

final clockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final hydrationProvider =
    StateNotifierProvider<HydrationNotifier, HydrationState>((ref) {
  return HydrationNotifier(
    logsBox: ref.watch(waterLogsBoxProvider),
    settingsBox: ref.watch(hydrationSettingsBoxProvider),
    historyBox: ref.watch(hydrationHistoryBoxProvider),
    notificationService: ref.watch(notificationServiceProvider),
    now: ref.watch(clockProvider),
  );
});
