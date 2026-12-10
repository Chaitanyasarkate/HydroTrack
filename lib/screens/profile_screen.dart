import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/notification_service.dart';
import '../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/hydration_provider.dart';
import '../providers/profile_provider.dart';
import 'auth_screen.dart';

/// User profile, personalized daily hydration calculator, theme preferences,
/// reminder controls, and offline storage management screen.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _editNameDialog(
    BuildContext context,
    WidgetRef ref,
    String currentName,
  ) async {
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _EditNameDialog(initialName: currentName),
    );

    if (result != null && result.isNotEmpty) {
      await ref.read(profileProvider.notifier).updateName(result);
    }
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
                    'Custom Daily Goal',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Fine-tune your daily hydration target manually.',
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
                  Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final preset in const [2000, 2500, 3000, 3500])
                        ActionChip(
                          label: Text('$preset ml'),
                          onPressed: () {
                            setModalState(() => selectedGoal = preset);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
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
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text("Reset Today's Intake?"),
          content: const Text(
            'This will clear all water logs recorded today and reset your progress to 0 ml. Past daily history will be preserved.',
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
        );
      },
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

  int _computeGoalsMet(HydrationState state) {
    int count = state.isGoalReached ? 1 : 0;
    for (final total in state.archivedDailyTotals.values) {
      if (total >= state.dailyGoalMl) count++;
    }
    return count;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final auth = ref.watch(authProvider);
    final hydration = ref.watch(hydrationProvider);
    final reminders = ref.watch(reminderSettingsProvider);
    final theme = Theme.of(context);
    final hydro = context.hydroColors;

    final goalsMet = _computeGoalsMet(hydration);
    final recommendedMl = profile.recommendedGoalMl;
    final matchesRecommended = hydration.dailyGoalMl == recommendedMl;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Profile',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Personal hydration targets & preferences',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Edit profile name',
                  onPressed: () =>
                      _editNameDialog(context, ref, profile.name),
                  icon: const Icon(Icons.edit_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                hydro.waterTop,
                                hydro.waterBottom,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            profile.initials,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile.name,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Daily target: ${hydration.dailyGoalMl} ml',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: _ProfileStatTile(
                            icon: Icons.water_drop_rounded,
                            label: 'Today',
                            value: '${hydration.currentIntakeMl} ml',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ProfileStatTile(
                            icon: Icons.verified_rounded,
                            label: 'Goals Met',
                            value: '$goalsMet days',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ProfileStatTile(
                            icon: Icons.local_fire_department_rounded,
                            label: 'Tracked Days',
                            value: '${hydration.archivedDailyTotals.length + 1}',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Divider(color: hydro.cardBorder),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            auth.hasAccount && !auth.isGuest
                                ? auth.email
                                : 'Offline Guest Session',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(context).push<bool>(
                              MaterialPageRoute<bool>(
                                builder: (_) =>
                                    const AuthScreen(isModalRoute: true),
                              ),
                            );
                          },
                          icon: const Icon(Icons.login_rounded, size: 16),
                          label: Text(
                            auth.hasAccount && !auth.isGuest
                                ? 'Account'
                                : 'Sign In',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.track_changes_rounded,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Hydration Goal Calculator',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Icon(
                          Icons.monitor_weight_rounded,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Body Weight',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Decrease weight',
                          onPressed: profile.weightKg > 30
                              ? () => ref
                                  .read(profileProvider.notifier)
                                  .updateWeightKg(profile.weightKg - 1)
                              : null,
                          icon: const Icon(Icons.remove_rounded, size: 18),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            '${profile.weightKg} kg',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Increase weight',
                          onPressed: profile.weightKg < 200
                              ? () => ref
                                  .read(profileProvider.notifier)
                                  .updateWeightKg(profile.weightKg + 1)
                              : null,
                          icon: const Icon(Icons.add_rounded, size: 18),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Icon(
                          Icons.fitness_center_rounded,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Activity Level',
                          style: theme.textTheme.bodyLarge?.copyWith(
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
                        for (final level in ActivityLevel.values)
                          ChoiceChip(
                            label: Text(level.label),
                            selected: profile.activityLevel == level,
                            onSelected: (_) {
                              ref
                                  .read(profileProvider.notifier)
                                  .updateActivityLevel(level);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Icon(
                          Icons.wb_sunny_rounded,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Climate',
                          style: theme.textTheme.bodyLarge?.copyWith(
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
                        for (final climate in ClimateType.values)
                          ChoiceChip(
                            label: Text(climate.label),
                            selected: profile.climate == climate,
                            onSelected: (_) {
                              ref
                                  .read(profileProvider.notifier)
                                  .updateClimate(climate);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Recommended Intake',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$recommendedMl ml / day',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => _openGoalSheet(
                              context,
                              ref,
                              hydration.dailyGoalMl,
                            ),
                            child: const Text('Custom'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: matchesRecommended
                            ? null
                            : () async {
                                await ref
                                    .read(hydrationProvider.notifier)
                                    .updateDailyGoal(recommendedMl);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        duration: const Duration(seconds: 2),
                                        content: Text(
                                          'Daily goal updated to $recommendedMl ml',
                                        ),
                                      ),
                                    );
                                }
                              },
                        child: Text(
                          matchesRecommended
                              ? 'Recommended Goal Active'
                              : 'Apply Goal ($recommendedMl ml)',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appearance & Reminders',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Theme',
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
                    const SizedBox(height: 12),
                    Divider(color: hydro.cardBorder),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Hydration Reminders'),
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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Offline Storage',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'All logs, goals, and profile settings stay strictly offline on this device.',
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

class _ProfileStatTile extends StatelessWidget {
  const _ProfileStatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hydro = context.hydroColors;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hydro.cardBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(height: 6),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

String _formatHour(int hour) {
  final h = hour.clamp(0, 23);
  final suffix = h >= 12 ? 'PM' : 'AM';
  final display = h % 12 == 0 ? 12 : h % 12;
  return '$display $suffix';
}

class _EditNameDialog extends StatefulWidget {
  const _EditNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    if (trimmed.isNotEmpty) {
      Navigator.of(context).pop(trimmed);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Profile Name'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        maxLength: 32,
        decoration: const InputDecoration(
          labelText: 'Display name',
          hintText: 'Enter your name',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
