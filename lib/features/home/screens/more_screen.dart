import '../../notes/screens/notes_screen.dart';

import 'package:flutter/material.dart';

// TODO (Checkpoint 2/3): ganti placeholder dengan layar asli teman:
// import '../notes/notes_screen.dart';   // Orang 1
// import '../stats/stats_screen.dart';   // Orang 6
// import '../stats/profile_screen.dart'; // Orang 6

/// Tab "Lainnya": pintu masuk ke Catatan, Statistik, dan Profil.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lainnya')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _MenuTile(
            icon: Icons.sticky_note_2_outlined,
            title: 'Catatan Belajar',
            subtitle: 'Rangkuman materi per mata kuliah',
            onTap: () => _open(context, const NotesScreen()),
            // TODO: () => _open(context, const NotesScreen()),
          ),
          _MenuTile(
            icon: Icons.bar_chart_outlined,
            title: 'Statistik',
            subtitle: 'Jam belajar 7 hari terakhir',
            onTap: () => _open(context, const _ComingSoon(title: 'Statistik')),
            // TODO: () => _open(context, const StatsScreen()),
          ),
          _MenuTile(
            icon: Icons.person_outline,
            title: 'Profil',
            subtitle: 'Info akun & keluar',
            onTap: () => _open(context, const _ComingSoon(title: 'Profil')),
            // TODO: () => _open(context, const ProfileScreen()),
          ),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

class _ComingSoon extends StatelessWidget {
  final String title;

  const _ComingSoon({required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text('Layar $title sedang dikerjakan')),
    );
  }
}
