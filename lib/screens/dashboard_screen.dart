import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/notification_service.dart';
import '../core/theme/app_theme.dart';
import '../models/water_log.dart';
import '../providers/hydration_provider.dart';
import 'widgets/circular_progress_ring.dart';
import 'widgets/quick_add_grid.dart';

/// Analytics & daily log dashboard displaying the progress ring,
/// 7-day hydration history, reminder controls, and today's intake log list.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _openReminderSheet(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return Consumer(
          builder: (context, sheetRef, _) {
            final settings = sheetRef.watch(reminderSettingsProvider);
            final hydration = sheetRef.watch(hydrationProvider);
            final theme = Theme.of(context);

            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Hydration Reminders',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Smart reminders pause automatically once your daily goal is met.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable daily reminders'),
                    subtitle: Text(
                      settings.enabled
                          ? 'Every ${settings.intervalMinutes} min (${_formatHour(settings.startHour)} – ${_formatHour(settings.endHour)})'
                          : 'Reminders are currently paused',
                    ),
                    value: settings.enabled,
                    onChanged: (enabled) {
                      sheetRef
                          .read(reminderSettingsProvider.notifier)
                          .setEnabled(
                            enabled: enabled,
                            goalReachedToday: hydration.isGoalReached,
                          );
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Reminder Interval',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final minutes in const [60, 90, 120, 180])
                        ChoiceChip(
                          label: Text(
                            minutes >= 60 && minutes % 60 == 0
                                ? '${minutes ~/ 60}h'
                                : '${minutes}m',
                          ),
                          selected: settings.intervalMinutes == minutes,
                          onSelected: settings.enabled
                              ? (_) {
                                  sheetRef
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
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await sheetRef
                          .read(notificationServiceProvider)
                          .requestPermissions();
                      await sheetRef
                          .read(notificationServiceProvider)
                          .showTestNotification();
                    },
                    icon: const Icon(Icons.notifications_active_rounded, size: 18),
                    label: const Text('Send Test Notification'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hydration = ref.watch(hydrationProvider);
    final reminders = ref.watch(reminderSettingsProvider);
    final theme = Theme.of(context);
    final hydro = context.hydroColors;

    final reversedLogs = hydration.logs.reversed.toList(growable: false);
    final weeklyData = _buildLastSevenDays(hydration);
    final avgMl = weeklyData.isEmpty
        ? 0
        : (weeklyData.fold<int>(0, (sum, d) => sum + d.ml) / weeklyData.length)
            .round();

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
                        'Dashboard',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Daily summary & 7-day hydration trends',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Reminder settings',
                  onPressed: () => _openReminderSheet(context, ref),
                  icon: Icon(
                    reminders.enabled
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_none_rounded,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    CircularProgressRing(
                      progress: hydration.progress,
                      currentMl: hydration.currentIntakeMl,
                      goalMl: hydration.dailyGoalMl,
                      size: 158,
                      strokeWidth: 14,
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _StatRow(
                            icon: Icons.water_drop_rounded,
                            label: 'Logged Today',
                            value: '${hydration.currentIntakeMl} ml',
                          ),
                          const SizedBox(height: 12),
                          _StatRow(
                            icon: Icons.track_changes_rounded,
                            label: 'Daily Goal',
                            value: '${hydration.dailyGoalMl} ml',
                          ),
                          const SizedBox(height: 12),
                          _StatRow(
                            icon: Icons.local_drink_rounded,
                            label: 'Entries',
                            value: '${hydration.logs.length} drinks',
                          ),
                          const SizedBox(height: 12),
                          _StatRow(
                            icon: Icons.trending_up_rounded,
                            label: '7-Day Avg',
                            value: '$avgMl ml',
                          ),
                        ],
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Last 7 Days',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Goal: ${hydration.dailyGoalMl} ml',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _WeeklyBarChart(
                      days: weeklyData,
                      goalMl: hydration.dailyGoalMl,
                      successColor: hydro.success,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    "Today's Logs",
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (hydration.logs.isNotEmpty)
                  TextButton.icon(
                    onPressed: () {
                      ref.read(hydrationProvider.notifier).undoLastLog();
                    },
                    icon: const Icon(Icons.undo_rounded, size: 16),
                    label: const Text('Undo last'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (reversedLogs.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 28,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.water_drop_rounded,
                        size: 32,
                        color: theme.colorScheme.primary.withValues(alpha: 0.6),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No drinks logged yet today',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Switch to the Bottle tab to log your first glass.',
                        style: theme.textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else
              Card(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: reversedLogs.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    indent: 68,
                    color: hydro.cardBorder,
                  ),
                  itemBuilder: (context, index) {
                    return _WaterLogTile(log: reversedLogs[index]);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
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
    return Row(
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                value,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DayPoint {
  const _DayPoint({
    required this.label,
    required this.ml,
    required this.isToday,
  });

  final String label;
  final int ml;
  final bool isToday;
}

List<_DayPoint> _buildLastSevenDays(HydrationState state) {
  const shortWeekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final today = DateTime.now();
  final points = <_DayPoint>[];

  for (int offset = 6; offset >= 0; offset--) {
    final day = DateTime(today.year, today.month, today.day)
        .subtract(Duration(days: offset));
    final key =
        '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    final isToday = offset == 0;
    final ml = isToday
        ? state.currentIntakeMl
        : (state.archivedDailyTotals[key] ?? 0);

    points.add(
      _DayPoint(
        label: isToday ? 'Today' : shortWeekdays[day.weekday - 1],
        ml: ml,
        isToday: isToday,
      ),
    );
  }

  return points;
}

class _WeeklyBarChart extends StatelessWidget {
  const _WeeklyBarChart({
    required this.days,
    required this.goalMl,
    required this.successColor,
  });

  final List<_DayPoint> days;
  final int goalMl;
  final Color successColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hydro = context.hydroColors;

    int maxValue = goalMl > 0 ? goalMl : 2500;
    for (final d in days) {
      maxValue = math.max(maxValue, d.ml);
    }

    return SizedBox(
      height: 145,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: days.map((day) {
          final ratio = maxValue > 0 ? (day.ml / maxValue).clamp(0.0, 1.0) : 0.0;
          final barHeight = day.ml == 0 ? 6.0 : math.max(12.0, 96.0 * ratio);
          final metGoal = day.ml >= goalMl && goalMl > 0;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    day.ml > 0 ? '${(day.ml / 1000).toStringAsFixed(1)}L' : '0',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutCubic,
                    height: barHeight,
                    width: 22,
                    decoration: BoxDecoration(
                      color: day.ml == 0
                          ? hydro.ringTrack
                          : (metGoal
                              ? successColor
                              : (day.isToday
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.primary
                                      .withValues(alpha: 0.55))),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    day.label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight:
                          day.isToday ? FontWeight.w700 : FontWeight.w500,
                      color: day.isToday
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _WaterLogTile extends StatelessWidget {
  const _WaterLogTile({required this.log});

  final WaterLog log;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final option = kBeverageOptions.firstWhere(
      (b) => b.label.toLowerCase() == log.beverageType.toLowerCase(),
      orElse: () => kBeverageOptions.first,
    );

    final hour = log.timestamp.hour.toString().padLeft(2, '0');
    final minute = log.timestamp.minute.toString().padLeft(2, '0');

    return ListTile(
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: option.color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(option.icon, size: 20, color: option.color),
      ),
      title: Text(
        '+${log.amountMl} ml',
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        log.beverageType,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Text(
        '$hour:$minute',
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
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
