import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../providers/hydration_provider.dart';
import 'widgets/animated_water_bottle.dart';
import 'widgets/quick_add_grid.dart';

/// Primary interactive hydration screen featuring the animated water bottle
/// and quick-add beverage controls.
class BottleViewScreen extends ConsumerWidget {
  const BottleViewScreen({super.key});

  Future<void> _handleAddWater(
    BuildContext context,
    WidgetRef ref,
    int ml,
    String type,
  ) async {
    final addFuture = ref.read(hydrationProvider.notifier).addWater(ml, type);

    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text('Added +$ml ml ($type)'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () {
                ref.read(hydrationProvider.notifier).undoLastLog();
              },
            ),
          ),
        );
    }

    await addFuture;
  }

  Future<void> _handleUndo(BuildContext context, WidgetRef ref) async {
    final current = ref.read(hydrationProvider);
    if (current.logs.isEmpty) return;

    final removed = current.logs.last;
    final undoFuture = ref.read(hydrationProvider.notifier).undoLastLog();

    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(
              'Removed ${removed.amountMl} ml (${removed.beverageType})',
            ),
          ),
        );
    }

    await undoFuture;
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
                    'Set your target daily fluid intake.',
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

  String _statusMessage(HydrationState state) {
    if (state.isGoalReached) {
      return 'Daily goal reached! Great hydration today.';
    }
    if (state.progress >= 0.75) {
      return 'Almost there — just ${state.remainingMl} ml to go.';
    }
    if (state.progress >= 0.4) {
      return 'Steady pace! Keep sipping through the day.';
    }
    if (state.currentIntakeMl > 0) {
      return 'Good start — ${state.remainingMl} ml remaining.';
    }
    return 'Start your day with a refreshing glass of water.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hydration = ref.watch(hydrationProvider);
    final theme = Theme.of(context);
    final hydro = context.hydroColors;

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
                        'HydroTrack',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatTodayLabel(DateTime.now()),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Undo last log',
                  onPressed: hydration.logs.isEmpty
                      ? null
                      : () => _handleUndo(context, ref),
                  icon: const Icon(Icons.undo_rounded, size: 20),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Adjust daily goal',
                  onPressed: () =>
                      _openGoalSheet(context, ref, hydration.dailyGoalMl),
                  icon: const Icon(Icons.track_changes_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 22,
                ),
                child: Column(
                  children: [
                    AnimatedWaterBottle(
                      progress: hydration.progress,
                      currentMl: hydration.currentIntakeMl,
                      goalMl: hydration.dailyGoalMl,
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: (hydration.isGoalReached
                                ? hydro.success
                                : theme.colorScheme.primary)
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            hydration.isGoalReached
                                ? Icons.emoji_events_rounded
                                : Icons.auto_awesome_rounded,
                            size: 16,
                            color: hydration.isGoalReached
                                ? hydro.success
                                : theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _statusMessage(hydration),
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: hydration.isGoalReached
                                    ? hydro.success
                                    : theme.colorScheme.primary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Quick Add',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            QuickAddGrid(
              onAddWater: (ml, type) =>
                  _handleAddWater(context, ref, ml, type),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatTodayLabel(DateTime date) {
  const weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${weekdays[date.weekday - 1]}, ${months[date.month - 1]} ${date.day}';
}
