import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../providers/hydration_provider.dart';

/// Persisted user preferences for hydration reminder notifications.
@immutable
class ReminderSettings {
  const ReminderSettings({
    this.enabled = true,
    this.startHour = 8,
    this.endHour = 22,
    this.intervalMinutes = 120,
  });

  final bool enabled;
  final int startHour;
  final int endHour;
  final int intervalMinutes;

  ReminderSettings copyWith({
    bool? enabled,
    int? startHour,
    int? endHour,
    int? intervalMinutes,
  }) {
    return ReminderSettings(
      enabled: enabled ?? this.enabled,
      startHour: startHour ?? this.startHour,
      endHour: endHour ?? this.endHour,
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
    );
  }
}

/// Manages offline local hydration reminder notifications using timezone-aware scheduling.
class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    this._enabled = true,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// Creates a no-op notification service for widget/unit tests.
  NotificationService.noop()
      : _plugin = FlutterLocalNotificationsPlugin(),
        _enabled = false;

  final FlutterLocalNotificationsPlugin _plugin;
  final bool _enabled;
  bool _initialized = false;
  bool _pluginAvailable = true;

  static const String channelId = 'hydrotrack_reminders';
  static const String channelName = 'Hydration Reminders';
  static const String channelDescription =
      'Gentle reminders to drink water and stay on track with your daily goal.';
  static const String reminderTitle = 'Time to hydrate!';
  static const String reminderBody =
      'Time to hydrate! Log a 250ml glass of water to stay on track.';

  static const int _baseReminderId = 1000;
  static const int _maxReminderSlots = 48;

  bool get _isSupportedMobilePlatform {
    if (!_enabled || !_pluginAvailable || kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  Future<void> init() async {
    if (_initialized) return;

    tz.initializeTimeZones();
    _configureLocalTimeZone();

    if (!_isSupportedMobilePlatform) {
      _initialized = true;
      return;
    }

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    try {
      await _plugin.initialize(settings: initSettings);

      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidImpl = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await androidImpl?.createNotificationChannel(
          const AndroidNotificationChannel(
            channelId,
            channelName,
            description: channelDescription,
            importance: Importance.defaultImportance,
          ),
        );
      }
    } on Object {
      // Gracefully degrade when running in headless test environments
      // where the native platform plugin implementation is not registered.
      _pluginAvailable = false;
    }
    _initialized = true;
  }

  /// Resolves the device's current local timezone in `tz.timeZoneDatabase`
  /// completely offline without requiring external platform channel lookups.
  void _configureLocalTimeZone([DateTime? referenceNow]) {
    final now = referenceNow ?? DateTime.now();
    final targetOffsetMs = now.timeZoneOffset.inMilliseconds;
    final zoneName = now.timeZoneName;

    final locations = tz.timeZoneDatabase.locations;
    if (locations.containsKey(zoneName)) {
      tz.setLocalLocation(locations[zoneName]!);
      return;
    }

    tz.Location? matchedLocation;
    for (final location in locations.values) {
      final tzZone = location.timeZone(now.millisecondsSinceEpoch);
      if (tzZone.offset.inMilliseconds == targetOffsetMs) {
        if (tzZone.abbreviation == zoneName) {
          tz.setLocalLocation(location);
          return;
        }
        matchedLocation ??= location;
      }
    }

    if (matchedLocation != null) {
      tz.setLocalLocation(matchedLocation);
      return;
    }

    // Fallback synthetic fixed-offset location if no named DB entry matches.
    tz.setLocalLocation(
      tz.Location(
        'Local',
        [tz.minTime],
        [0],
        [
          tz.TimeZone(
            now.timeZoneOffset,
            isDst: false,
            abbreviation: zoneName.isEmpty ? 'LOCAL' : zoneName,
          ),
        ],
      ),
    );
  }

  /// Requests OS notification permissions for Android 13+ (API 33+) and iOS/macOS.
  Future<bool> requestPermissions() async {
    await init();
    if (!_isSupportedMobilePlatform) return false;

    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      return granted ?? false;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final granted = await iosImpl?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }

    if (defaultTargetPlatform == TargetPlatform.macOS) {
      final macImpl = _plugin.resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin>();
      final granted = await macImpl?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }

    return false;
  }

  /// Computes the scheduled daily reminder timestamps between [startHour] and
  /// [endHour] every [intervalMinutes], rolling past times forward to tomorrow.
  @visibleForTesting
  List<tz.TZDateTime> buildReminderSchedule({
    int startHour = 8,
    int endHour = 22,
    int intervalMinutes = 120,
    DateTime? referenceNow,
  }) {
    final interval = intervalMinutes.clamp(30, 360);
    final clampedStart = startHour.clamp(0, 23);
    final clampedEnd = endHour.clamp(clampedStart, 23);
    final startMinutes = clampedStart * 60;
    final endMinutes = clampedEnd * 60;

    final now = referenceNow != null
        ? tz.TZDateTime.from(referenceNow, tz.local)
        : tz.TZDateTime.now(tz.local);

    final dates = <tz.TZDateTime>[];
    int slot = 0;

    for (int m = startMinutes;
        m <= endMinutes && slot < _maxReminderSlots;
        m += interval) {
      final hour = m ~/ 60;
      final minute = m % 60;

      var scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );
      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }
      dates.add(scheduled);
      slot++;
    }

    return dates;
  }

  /// Schedules repeating local notifications every 2 hours between
  /// 8:00 AM and 10:00 PM (by default) via [zonedSchedule].
  Future<void> scheduleHydrationReminders({
    int startHour = 8,
    int endHour = 22,
    int intervalMinutes = 120,
    DateTime? referenceNow,
  }) async {
    await init();
    await cancelAllReminders();

    if (!_isSupportedMobilePlatform) return;

    final schedule = buildReminderSchedule(
      startHour: startHour,
      endHour: endHour,
      intervalMinutes: intervalMinutes,
      referenceNow: referenceNow,
    );

    for (int slot = 0; slot < schedule.length; slot++) {
      await _plugin.zonedSchedule(
        id: _baseReminderId + slot,
        title: reminderTitle,
        body: reminderBody,
        scheduledDate: schedule[slot],
        notificationDetails: _notificationDetails(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  /// Synchronizes active reminder schedules against [settings] and whether the
  /// daily hydration goal has already been met today.
  Future<void> syncReminders({
    required ReminderSettings settings,
    required bool goalReachedToday,
    DateTime? referenceNow,
  }) async {
    if (!settings.enabled || goalReachedToday) {
      await init();
      await cancelAllReminders();
      return;
    }

    await scheduleHydrationReminders(
      startHour: settings.startHour,
      endHour: settings.endHour,
      intervalMinutes: settings.intervalMinutes,
      referenceNow: referenceNow,
    );
  }

  Future<void> showTestNotification() async {
    await init();
    if (!_isSupportedMobilePlatform) return;

    await _plugin.show(
      id: 999,
      title: 'HydroTrack Reminder Active',
      body: reminderBody,
      notificationDetails: _notificationDetails(),
    );
  }

  Future<void> cancelAllReminders() async {
    if (!_isSupportedMobilePlatform) return;
    for (int i = 0; i < _maxReminderSlots; i++) {
      await _plugin.cancel(id: _baseReminderId + i);
    }
  }

  NotificationDetails _notificationDetails() {
    const androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );

    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: false,
      presentSound: true,
    );

    return const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
  }
}

/// Manages persisted [ReminderSettings] and syncs OS notification schedules.
class ReminderSettingsNotifier extends StateNotifier<ReminderSettings> {
  ReminderSettingsNotifier({
    required Box<dynamic> settingsBox,
    required this._notificationService,
  })  : _settingsBox = settingsBox,
        super(readFromBox(settingsBox));

  final Box<dynamic> _settingsBox;
  final NotificationService _notificationService;

  static const String enabledKey = 'reminders_enabled';
  static const String startHourKey = 'reminders_start_hour';
  static const String endHourKey = 'reminders_end_hour';
  static const String intervalKey = 'reminders_interval_minutes';

  static ReminderSettings readFromBox(Box<dynamic> box) {
    final enabled = box.get(enabledKey, defaultValue: true) as bool;
    final startHour = box.get(startHourKey, defaultValue: 8) as int;
    final endHour = box.get(endHourKey, defaultValue: 22) as int;
    final interval = box.get(intervalKey, defaultValue: 120) as int;
    return ReminderSettings(
      enabled: enabled,
      startHour: startHour,
      endHour: endHour,
      intervalMinutes: interval,
    );
  }

  Future<void> setEnabled({
    required bool enabled,
    required bool goalReachedToday,
  }) async {
    if (enabled) {
      await _notificationService.requestPermissions();
    }
    final next = state.copyWith(enabled: enabled);
    await _persist(next);
    state = next;
    await _notificationService.syncReminders(
      settings: next,
      goalReachedToday: goalReachedToday,
    );
  }

  Future<void> updateSchedule({
    int? startHour,
    int? endHour,
    int? intervalMinutes,
    required bool goalReachedToday,
  }) async {
    final next = state.copyWith(
      startHour: startHour,
      endHour: endHour,
      intervalMinutes: intervalMinutes,
    );
    await _persist(next);
    state = next;
    await _notificationService.syncReminders(
      settings: next,
      goalReachedToday: goalReachedToday,
    );
  }

  Future<void> _persist(ReminderSettings settings) async {
    await _settingsBox.put(enabledKey, settings.enabled);
    await _settingsBox.put(startHourKey, settings.startHour);
    await _settingsBox.put(endHourKey, settings.endHour);
    await _settingsBox.put(intervalKey, settings.intervalMinutes);
  }
}

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService(),
);

final reminderSettingsProvider =
    StateNotifierProvider<ReminderSettingsNotifier, ReminderSettings>((ref) {
  return ReminderSettingsNotifier(
    settingsBox: ref.watch(hydrationSettingsBoxProvider),
    notificationService: ref.watch(notificationServiceProvider),
  );
});
