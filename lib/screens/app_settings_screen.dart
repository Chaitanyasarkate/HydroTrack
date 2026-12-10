import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/notification_service.dart';
import '../core/theme/app_theme.dart';
import '../providers/app_settings_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/hydration_provider.dart';
import '../providers/profile_provider.dart';
import 'auth_screen.dart';

/// Application settings screen covering offline authentication/security,
/// measurement units, appearance, hydration reminders, and local data controls.
class AppSettingsScreen extends ConsumerWidget {
  const AppSettingsScreen({super.key});

  Future<void> _openAuthScreen(BuildContext context) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const AuthScreen(isModalRoute: true),
      ),
    );
  }

  Future<void> _openGoalSheet(
    BuildContext context,
    WidgetRef ref,
    int currentGoal,
  ) async {
    int selectedGoal = currentGoal;

    final nextGoal = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final theme = Theme.of(context);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Daily Hydration Goal',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Adjust your daily target across all screens.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Text(
                      '$selectedGoal ml',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Slider(
                    value: selectedGoal.clamp(1000, 5000).toDouble(),
                    min: 1000,
                    max: 5000,
                    divisions: 40,
                    label: '$selectedGoal ml',
                    onChanged: (val) {
                      setModalState(() {
                        selectedGoal = (val / 100).round() * 100;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () =>
                        Navigator.of(sheetContext).pop(selectedGoal),
                    child: const Text('Save Daily Goal'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (nextGoal != null && nextGoal > 0) {
      await ref.read(hydrationProvider.notifier).updateDailyGoal(nextGoal);
    }
  }

  Future<void> _confirmResetToday(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Reset Today's Intake?"),
        content: const Text(
          "This clears today's water logs and resets today's progress to 0 ml.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(hydrationProvider.notifier).resetTodayLogs();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              duration: Duration(seconds: 2),
              content: Text("Today's hydration logs cleared"),
            ),
          );
      }
    }
  }

  Future<void> _confirmClearAllData(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear All App Data?'),
        content: const Text(
          'This will erase all hydration logs, 7-day history, local account credentials, and restore default app settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Clear Everything'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(hydrationProvider.notifier).clearAllHydrationData();
      await ref.read(appSettingsProvider.notifier).resetDefaults();
      await ref.read(authProvider.notifier).clearAccount();
      await ref.read(profileProvider.notifier).updateThemeMode(ThemeMode.system);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              duration: Duration(seconds: 2),
              content: Text('All local app data cleared'),
            ),
          );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final profile = ref.watch(profileProvider);
    final settings = ref.watch(appSettingsProvider);
    final hydration = ref.watch(hydrationProvider);
    final reminders = ref.watch(reminderSettingsProvider);
    final theme = Theme.of(context);
    final hydro = context.hydroColors;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'App Settings',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Account access, units, reminders & offline preferences',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),

            // Account & Authentication
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Account & Authentication',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      auth.hasAccount && !auth.isGuest
                          ? 'Signed in locally as ${auth.email}'
                          : 'Using Offline Guest Mode (no login required)',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: () => _openAuthScreen(context),
                          icon: const Icon(Icons.login_rounded, size: 18),
                          label: Text(
                            auth.hasAccount
                                ? 'Switch / Sign In'
                                : 'Sign In / Create Account',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            ref.read(authProvider.notifier).signOut();
                          },
                          icon: const Icon(Icons.logout_rounded, size: 18),
                          label: const Text('Sign Out / Lock'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Divider(color: hydro.cardBorder),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Require Sign-In on Launch'),
                      subtitle: const Text(
                        'Show the authentication page first when opening HydroTrack',
                      ),
                      value: auth.requireAuthOnLaunch,
                      onChanged: (value) {
                        ref
                            .read(authProvider.notifier)
                            .setRequireAuthOnLaunch(value);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Appearance & Display Units
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.palette_rounded,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Appearance & Units',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Theme Mode',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          avatar: const Icon(Icons.brightness_auto_rounded, size: 16),
                          label: const Text('System'),
                          selected: profile.themeMode == ThemeMode.system,
                          onSelected: (_) {
                            ref
                                .read(profileProvider.notifier)
                                .updateThemeMode(ThemeMode.system);
                          },
                        ),
                        ChoiceChip(
                          avatar: const Icon(Icons.light_mode_rounded, size: 16),
                          label: const Text('Light'),
                          selected: profile.themeMode == ThemeMode.light,
                          onSelected: (_) {
                            ref
                                .read(profileProvider.notifier)
                                .updateThemeMode(ThemeMode.light);
                          },
                        ),
                        ChoiceChip(
                          avatar: const Icon(Icons.dark_mode_rounded, size: 16),
                          label: const Text('Dark'),
                          selected: profile.themeMode == ThemeMode.dark,
                          onSelected: (_) {
                            ref
                                .read(profileProvider.notifier)
                                .updateThemeMode(ThemeMode.dark);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Icon(
                          Icons.straighten_rounded,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Preferred Unit',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final unit in VolumeUnit.values)
                          ChoiceChip(
                            label: Text(unit.longLabel),
                            selected: settings.volumeUnit == unit,
                            onSelected: (_) {
                              ref
                                  .read(appSettingsProvider.notifier)
                                  .updateVolumeUnit(unit);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Divider(color: hydro.cardBorder),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.track_changes_rounded,
                        color: theme.colorScheme.primary,
                      ),
                      title: const Text('Daily Hydration Target'),
                      subtitle: Text(
                        settings.volumeUnit.format(hydration.dailyGoalMl),
                      ),
                      trailing: TextButton(
                        onPressed: () =>
                            _openGoalSheet(context, ref, hydration.dailyGoalMl),
                        child: const Text('Change'),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Haptic Feedback'),
                      subtitle: const Text('Subtle vibration when logging drinks'),
                      value: settings.hapticFeedbackEnabled,
                      onChanged: (value) {
                        ref
                            .read(appSettingsProvider.notifier)
                            .setHapticFeedback(value);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Hydration Reminders & Active Window
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.notifications_outlined,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Reminders & Quiet Hours',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Enable Hydration Reminders'),
                      subtitle: Text(
                        reminders.enabled
                            ? 'Every ${reminders.intervalMinutes} min (${_formatHour(reminders.startHour)} – ${_formatHour(reminders.endHour)})'
                            : 'Reminders are currently paused',
                      ),
                      value: reminders.enabled,
                      onChanged: (enabled) {
                        ref.read(reminderSettingsProvider.notifier).setEnabled(
                              enabled: enabled,
                              goalReachedToday: hydration.isGoalReached,
                            );
                      },
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Reminder Interval',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final minutes in const [60, 90, 120, 180])
                          ChoiceChip(
                            label: Text(
                              minutes >= 60 && minutes % 60 == 0
                                  ? '${minutes ~/ 60}h'
                                  : '${minutes}m',
                            ),
                            selected: reminders.intervalMinutes == minutes,
                            onSelected: reminders.enabled
                                ? (_) {
                                    ref
                                        .read(reminderSettingsProvider.notifier)
                                        .updateSchedule(
                                          intervalMinutes: minutes,
                                          goalReachedToday:
                                              hydration.isGoalReached,
                                        );
                                  }
                                : null,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _HourSelector(
                            label: 'Start Hour',
                            selectedHour: reminders.startHour,
                            hours: const [6, 7, 8, 9, 10],
                            enabled: reminders.enabled,
                            onChanged: (hour) {
                              ref
                                  .read(reminderSettingsProvider.notifier)
                                  .updateSchedule(
                                    startHour: hour,
                                    goalReachedToday: hydration.isGoalReached,
                                  );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _HourSelector(
                            label: 'End Hour',
                            selectedHour: reminders.endHour,
                            hours: const [19, 20, 21, 22, 23],
                            enabled: reminders.enabled,
                            onChanged: (hour) {
                              ref
                                  .read(reminderSettingsProvider.notifier)
                                  .updateSchedule(
                                    endHour: hour,
                                    goalReachedToday: hydration.isGoalReached,
                                  );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await ref
                              .read(notificationServiceProvider)
                              .requestPermissions();
                          await ref
                              .read(notificationServiceProvider)
                              .showTestNotification();
                        },
                        icon: const Icon(
                          Icons.notifications_active_rounded,
                          size: 18,
                        ),
                        label: const Text('Send Test Notification'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Data & Offline Privacy
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Data & Offline Privacy',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'HydroTrack v1.0.0 runs 100% offline using local Hive storage. Zero cloud sync, tracking, or external servers.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: hydration.logs.isEmpty
                            ? null
                            : () => _confirmResetToday(context, ref),
                        icon: const Icon(Icons.delete_sweep_rounded, size: 18),
                        label: const Text("Reset Today's Intake"),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _confirmClearAllData(context, ref),
                        icon: Icon(
                          Icons.delete_sweep_rounded,
                          size: 18,
                          color: theme.colorScheme.error,
                        ),
                        label: Text(
                          'Clear All App Data',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HourSelector extends StatelessWidget {
  const _HourSelector({
    required this.label,
    required this.selectedHour,
    required this.hours,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final int selectedHour;
  final List<int> hours;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveHours = hours.contains(selectedHour)
        ? hours
        : (<int>[...hours, selectedHour]..sort());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<int>(
          initialValue: selectedHour,
          isExpanded: true,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          items: [
            for (final h in effectiveHours)
              DropdownMenuItem<int>(
                value: h,
                child: Text(_formatHour(h)),
              ),
          ],
          onChanged: enabled
              ? (val) {
                  if (val != null) onChanged(val);
                }
              : null,
        ),
      ],
    );
  }
}

String _formatHour(int hour) {
  final h = hour.clamp(0, 23);
  final suffix = h >= 12 ? 'PM' : 'AM';
  final display = h % 12 == 0 ? 12 : h % 12;
  return '$display $suffix';
}
