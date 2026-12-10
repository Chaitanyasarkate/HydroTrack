import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/notification_service.dart';
import '../providers/hydration_provider.dart';
import 'bottle_view_screen.dart';
import 'dashboard_screen.dart';
import 'profile_screen.dart';
import 'app_settings_screen.dart';

/// Root navigation shell hosting the Bottle View, Dashboard, Profile, and Settings screens.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(hydrationProvider.notifier).checkNewDayReset();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<HydrationState>(hydrationProvider, (previous, next) {
      if (previous?.isGoalReached != next.isGoalReached) {
        final reminders = ref.read(reminderSettingsProvider);
        ref.read(notificationServiceProvider).syncReminders(
              settings: reminders,
              goalReachedToday: next.isGoalReached,
            );
      }
    });

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: const <Widget>[
          BottleViewScreen(),
          DashboardScreen(),
          ProfileScreen(),
          AppSettingsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.water_drop_outlined),
            selectedIcon: Icon(Icons.water_drop_rounded),
            label: 'Bottle',
          ),
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
