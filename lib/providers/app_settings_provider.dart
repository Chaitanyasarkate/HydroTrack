import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import 'hydration_provider.dart';

/// Preferred fluid measurement display unit.
enum VolumeUnit {
  ml('ml', 'Milliliters (ml)'),
  oz('oz', 'Fluid Ounces (fl oz)');

  const VolumeUnit(this.shortLabel, this.longLabel);

  final String shortLabel;
  final String longLabel;

  /// Formats a milliliter amount using the selected unit.
  String format(int milliliters) {
    if (this == VolumeUnit.ml) {
      return '$milliliters ml';
    }
    final ounces = milliliters / 29.5735;
    return '${ounces.toStringAsFixed(1)} oz';
  }
}

/// Persisted general application preferences stored offline in Hive.
@immutable
class AppSettingsState {
  const AppSettingsState({
    this.volumeUnit = VolumeUnit.ml,
    this.hapticFeedbackEnabled = true,
    this.showQuickTips = true,
  });

  final VolumeUnit volumeUnit;
  final bool hapticFeedbackEnabled;
  final bool showQuickTips;

  AppSettingsState copyWith({
    VolumeUnit? volumeUnit,
    bool? hapticFeedbackEnabled,
    bool? showQuickTips,
  }) {
    return AppSettingsState(
      volumeUnit: volumeUnit ?? this.volumeUnit,
      hapticFeedbackEnabled:
          hapticFeedbackEnabled ?? this.hapticFeedbackEnabled,
      showQuickTips: showQuickTips ?? this.showQuickTips,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppSettingsState &&
        other.volumeUnit == volumeUnit &&
        other.hapticFeedbackEnabled == hapticFeedbackEnabled &&
        other.showQuickTips == showQuickTips;
  }

  @override
  int get hashCode => Object.hash(
        volumeUnit,
        hapticFeedbackEnabled,
        showQuickTips,
      );
}

/// Manages general app settings in Hive's settings box.
class AppSettingsNotifier extends StateNotifier<AppSettingsState> {
  AppSettingsNotifier({required Box<dynamic> settingsBox})
      : _settingsBox = settingsBox,
        super(readFromBox(settingsBox));

  final Box<dynamic> _settingsBox;

  static const String unitKey = 'app_volume_unit';
  static const String hapticsKey = 'app_haptic_feedback';
  static const String quickTipsKey = 'app_show_quick_tips';

  static AppSettingsState readFromBox(Box<dynamic> box) {
    final rawUnit = box.get(unitKey);
    final unit = rawUnit is String
        ? VolumeUnit.values.firstWhere(
            (u) => u.name == rawUnit,
            orElse: () => VolumeUnit.ml,
          )
        : VolumeUnit.ml;

    final haptics = box.get(hapticsKey, defaultValue: true) == true;
    final quickTips = box.get(quickTipsKey, defaultValue: true) == true;

    return AppSettingsState(
      volumeUnit: unit,
      hapticFeedbackEnabled: haptics,
      showQuickTips: quickTips,
    );
  }

  Future<void> updateVolumeUnit(VolumeUnit unit) async {
    state = state.copyWith(volumeUnit: unit);
    await _settingsBox.put(unitKey, unit.name);
  }

  Future<void> setHapticFeedback(bool enabled) async {
    state = state.copyWith(hapticFeedbackEnabled: enabled);
    await _settingsBox.put(hapticsKey, enabled);
  }

  Future<void> setShowQuickTips(bool enabled) async {
    state = state.copyWith(showQuickTips: enabled);
    await _settingsBox.put(quickTipsKey, enabled);
  }

  Future<void> resetDefaults() async {
    await _settingsBox.put(unitKey, VolumeUnit.ml.name);
    await _settingsBox.put(hapticsKey, true);
    await _settingsBox.put(quickTipsKey, true);
    state = const AppSettingsState();
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettingsState>((ref) {
  return AppSettingsNotifier(
    settingsBox: ref.watch(hydrationSettingsBoxProvider),
  );
});
