import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../notes/screens/notes_screen.dart';
import '../../stats/screens/profile_screen.dart';
import '../../stats/screens/stats_screen.dart';

/// Tab "Lainnya": pintu masuk ke Catatan, Statistik, dan Profil.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final categories = AppCategoryColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Lainnya')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _MenuTile(
            icon: Icons.sticky_note_2_outlined,
            iconBackgroundColor: categories.notesContainer,
            iconColor: categories.notesOnContainer,
            title: 'Catatan Belajar',
            subtitle: 'Rangkuman materi per mata kuliah',
            onTap: () => _open(context, const NotesScreen()),
          ),
          _MenuTile(
            icon: Icons.bar_chart_outlined,
            iconBackgroundColor: categories.focusContainer,
            iconColor: categories.focusOnContainer,
            title: 'Statistik',
            subtitle: 'Jam belajar 7 hari terakhir',
            onTap: () => _open(context, const StatsScreen()),
          ),
          _MenuTile(
            icon: Icons.person_outline,
            iconBackgroundColor: colors.primaryContainer,
            iconColor: colors.primary,
            title: 'Profil',
            subtitle: 'Info akun & keluar',
            onTap: () => _open(context, const ProfileScreen()),
          ),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final Color iconBackgroundColor;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.iconBackgroundColor,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: iconBackgroundColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Icon(Icons.chevron_right, color: colors.secondary),
      onTap: onTap,
    );
  }
}
