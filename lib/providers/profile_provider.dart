import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:material_ui/material_ui.dart';

import 'hydration_provider.dart';

/// Physical activity level used to compute personalized daily hydration goals.
enum ActivityLevel {
  sedentary('Sedentary', 0),
  moderate('Moderate', 350),
  active('Active', 650),
  athlete('Athlete', 950);

  const ActivityLevel(this.label, this.bonusMl);

  final String label;
  final int bonusMl;
}

/// Ambient climate factor used to refine daily hydration targets.
enum ClimateType {
  temperate('Temperate', 0),
  warm('Warm', 250),
  hot('Hot', 500);

  const ClimateType(this.label, this.bonusMl);

  final String label;
  final int bonusMl;
}

/// Persisted offline user profile and appearance preferences.
@immutable
class UserProfile {
  const UserProfile({
    this.name = 'Hydro User',
    this.weightKg = 70,
    this.activityLevel = ActivityLevel.moderate,
    this.climate = ClimateType.temperate,
    this.themeMode = ThemeMode.system,
  });

  final String name;
  final int weightKg;
  final ActivityLevel activityLevel;
  final ClimateType climate;
  final ThemeMode themeMode;

  /// Computes a recommended daily water target in milliliters rounded to 50 ml.
  int get recommendedGoalMl {
    final raw = weightKg * 35 + activityLevel.bonusMl + climate.bonusMl;
    final rounded = ((raw + 25) ~/ 50) * 50;
    return rounded.clamp(1200, 5000);
  }

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'HU';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  UserProfile copyWith({
    String? name,
    int? weightKg,
    ActivityLevel? activityLevel,
    ClimateType? climate,
    ThemeMode? themeMode,
  }) {
    return UserProfile(
      name: name ?? this.name,
      weightKg: weightKg ?? this.weightKg,
      activityLevel: activityLevel ?? this.activityLevel,
      climate: climate ?? this.climate,
      themeMode: themeMode ?? this.themeMode,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserProfile &&
        other.name == name &&
        other.weightKg == weightKg &&
        other.activityLevel == activityLevel &&
        other.climate == climate &&
        other.themeMode == themeMode;
  }

  @override
  int get hashCode => Object.hash(
        name,
        weightKg,
        activityLevel,
        climate,
        themeMode,
      );
}

/// Manages offline persistence of [UserProfile] in Hive's settings box.
class ProfileNotifier extends StateNotifier<UserProfile> {
  ProfileNotifier({required Box<dynamic> settingsBox})
      : _settingsBox = settingsBox,
        super(readFromBox(settingsBox));

  final Box<dynamic> _settingsBox;

  static const String nameKey = 'profile_name';
  static const String weightKgKey = 'profile_weight_kg';
  static const String activityKey = 'profile_activity_level';
  static const String climateKey = 'profile_climate';
  static const String themeModeKey = 'profile_theme_mode';

  static UserProfile readFromBox(Box<dynamic> box) {
    final rawName = box.get(nameKey);
    final name = rawName is String && rawName.trim().isNotEmpty
        ? rawName.trim()
        : 'Hydro User';

    final rawWeight = box.get(weightKgKey);
    final weightKg =
        rawWeight is int ? rawWeight.clamp(30, 200) : 70;

    final rawActivity = box.get(activityKey);
    final activityLevel = rawActivity is String
        ? ActivityLevel.values.firstWhere(
            (e) => e.name == rawActivity,
            orElse: () => ActivityLevel.moderate,
          )
        : ActivityLevel.moderate;

    final rawClimate = box.get(climateKey);
    final climate = rawClimate is String
        ? ClimateType.values.firstWhere(
            (e) => e.name == rawClimate,
            orElse: () => ClimateType.temperate,
          )
        : ClimateType.temperate;

    final rawTheme = box.get(themeModeKey);
    final themeMode = rawTheme is String
        ? ThemeMode.values.firstWhere(
            (e) => e.name == rawTheme,
            orElse: () => ThemeMode.system,
          )
        : ThemeMode.system;

    return UserProfile(
      name: name,
      weightKg: weightKg,
      activityLevel: activityLevel,
      climate: climate,
      themeMode: themeMode,
    );
  }

  Future<void> updateName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    state = state.copyWith(name: trimmed);
    await _settingsBox.put(nameKey, trimmed);
  }

  Future<void> updateWeightKg(int weightKg) async {
    final clamped = weightKg.clamp(30, 200);
    state = state.copyWith(weightKg: clamped);
    await _settingsBox.put(weightKgKey, clamped);
  }

  Future<void> updateActivityLevel(ActivityLevel level) async {
    state = state.copyWith(activityLevel: level);
    await _settingsBox.put(activityKey, level.name);
  }

  Future<void> updateClimate(ClimateType climate) async {
    state = state.copyWith(climate: climate);
    await _settingsBox.put(climateKey, climate.name);
  }

  Future<void> updateThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _settingsBox.put(themeModeKey, mode.name);
  }
}

final profileProvider =
    StateNotifierProvider<ProfileNotifier, UserProfile>((ref) {
  return ProfileNotifier(
    settingsBox: ref.watch(hydrationSettingsBoxProvider),
  );
});
