import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../features/stats/screens/profile_screen.dart';
import '../../../features/stats/screens/stats_screen.dart';
import '../../../features/timer/screens/timer_screen.dart';
import '../../schedule/screens/schedule_screen.dart';
import '../../../services/auth_service.dart';

/// Halaman sementara setelah login.
// TODO(Orang 7): ganti dengan MainNavigation di AuthGate.
class HomePlaceholderScreen extends StatelessWidget {
  const HomePlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthService>();
    final user = auth.currentUser;
    final displayName = (user?.displayName?.isNotEmpty ?? false)
        ? user!.displayName!
        : (user?.email ?? '');

    return Scaffold(
      appBar: AppBar(title: const Text('StudyFlow')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Halo, $displayName',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              // TODO(sementara): hapus saat MainNavigation sudah ada.
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TimerScreen()),
                ),
                icon: const Icon(Icons.timer_outlined),
                label: const Text('Buka Timer (sementara)'),
              ),
              const SizedBox(height: 12),
              // TODO(sementara): hapus saat MainNavigation sudah ada.
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const StatsScreen()),
                ),
                icon: const Icon(Icons.bar_chart_rounded),
                label: const Text('Buka Statistik (sementara)'),
              ),
              const SizedBox(height: 12),
              // TODO(sementara): hapus saat MainNavigation sudah ada.
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                ),
                icon: const Icon(Icons.person_outline_rounded),
                label: const Text('Buka Profil (sementara)'),
              ),
              const SizedBox(height: 12),
              // Tombol sementara untuk membuka fitur Schedule
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ScheduleScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.calendar_month),
                  label: const Text('Lihat Jadwal'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => auth.signOut(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Logout'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
