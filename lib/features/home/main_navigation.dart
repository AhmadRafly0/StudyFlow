import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/more_screen.dart';

// TODO (Checkpoint 2/3): ganti placeholder dengan layar asli teman:
// import '../tasks/tasks_screen.dart';       // Orang 3
// import '../schedule/schedule_screen.dart'; // Orang 4
// import '../timer/timer_screen.dart';       // Orang 5

/// Kerangka navigasi bawah dengan 5 tab utama.
/// Dipanggil oleh AuthGate (Orang 2) setelah pengguna berhasil login.
class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;

  // Urutan index tab (dipakai juga oleh tombol "Lihat Semua" di Beranda)
  static const int tabBeranda = 0;
  static const int tabTugas = 1;
  static const int tabJadwal = 2;
  static const int tabTimer = 3;
  static const int tabLainnya = 4;

  void _goToTab(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeScreen(
        onSeeAllSchedule: () => _goToTab(tabJadwal),
        onSeeAllTasks: () => _goToTab(tabTugas),
      ),
      const _PlaceholderPage(title: 'Tugas'), // TODO: const TasksScreen()
      const _PlaceholderPage(title: 'Jadwal'), // TODO: const ScheduleScreen()
      const _PlaceholderPage(title: 'Timer'), // TODO: const TimerScreen()
      const MoreScreen(),
    ];

    return Scaffold(
      // IndexedStack menjaga state setiap tab tetap hidup
      // (misalnya Timer tidak ter-reset saat pindah tab).
      body: IndexedStack(index: _currentIndex, children: pages),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(),
          NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: _goToTab,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Beranda',
              ),
              NavigationDestination(
                icon: Icon(Icons.assignment_outlined),
                selectedIcon: Icon(Icons.assignment),
                label: 'Tugas',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month),
                label: 'Jadwal',
              ),
              NavigationDestination(
                icon: Icon(Icons.timer_outlined),
                selectedIcon: Icon(Icons.timer),
                label: 'Timer',
              ),
              NavigationDestination(
                icon: Icon(Icons.more_horiz),
                label: 'Lainnya',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Layar sementara untuk tab yang belum dikerjakan teman.
class _PlaceholderPage extends StatelessWidget {
  final String title;

  const _PlaceholderPage({required this.title});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Text(
          'Layar $title sedang dikerjakan',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}