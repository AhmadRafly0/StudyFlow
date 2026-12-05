import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../services/quote_service.dart';

// =====================================================================
// DATA TAMPILAN BERANDA
// ---------------------------------------------------------------------
// Checkpoint 2: masih memakai data contoh (dummy).
// Checkpoint 3: ganti dengan data asli dari Provider milik Orang 3 & 4,
// lalu ubah ScheduleModel / TaskModel menjadi kelas di bawah ini
// (lihat TODO di _HomeScreenState).
// =====================================================================

class HomeScheduleItem {
  final String subject;
  final String startTime; // '08:00'
  final String endTime; // '09:40'
  final String room;

  /// Diisi dari field `color` (int) koleksi schedules.
  /// null = memakai warna kartu default dari tema.
  final Color? color;

  const HomeScheduleItem({
    required this.subject,
    required this.startTime,
    required this.endTime,
    required this.room,
    this.color,
  });
}

class HomeTaskItem {
  final String id;
  final String title;
  final String subject;
  final DateTime deadline;
  final bool isDone;

  const HomeTaskItem({
    required this.id,
    required this.title,
    required this.subject,
    required this.deadline,
    required this.isDone,
  });

  HomeTaskItem copyWith({bool? isDone}) => HomeTaskItem(
        id: id,
        title: title,
        subject: subject,
        deadline: deadline,
        isDone: isDone ?? this.isDone,
      );
}

// =====================================================================
// LAYAR BERANDA
// =====================================================================

class HomeScreen extends StatefulWidget {
  /// Dipanggil saat "Lihat Semua" di bagian jadwal ditekan.
  final VoidCallback? onSeeAllSchedule;

  /// Dipanggil saat "Lihat Semua" di bagian tugas ditekan,
  /// juga dipakai tombol (+) sementara form tugas belum tersedia.
  final VoidCallback? onSeeAllTasks;

  const HomeScreen({super.key, this.onSeeAllSchedule, this.onSeeAllTasks});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final QuoteService _quoteService = QuoteService();
  late Future<Quote> _quoteFuture;

  // TODO (Checkpoint 3): ambil dari ScheduleProvider (Orang 4), filter
  // `day == DateTime.now().weekday`, urutkan berdasarkan startTime.
  final List<HomeScheduleItem> _todaySchedules = const [
    HomeScheduleItem(
      subject: 'Pemrograman Web',
      startTime: '08:00',
      endTime: '09:40',
      room: 'Ruang A',
    ),
    HomeScheduleItem(
      subject: 'Machine Learning',
      startTime: '10:00',
      endTime: '11:40',
      room: 'Ruang B',
    ),
    HomeScheduleItem(
      subject: 'Basis Data',
      startTime: '13:00',
      endTime: '14:40',
      room: 'Ruang C',
    ),
  ];

  // TODO (Checkpoint 3): ambil dari TaskProvider (Orang 3), filter
  // `!isDone`, urutkan berdasarkan deadline, ambil 3 teratas.
  late List<HomeTaskItem> _upcomingTasks;

  static const int _maxTasksShown = 3;

  @override
  void initState() {
    super.initState();
    _quoteFuture = _quoteService.fetchRandomQuote();

    final now = DateTime.now();
    _upcomingTasks = [
      HomeTaskItem(
        id: 'dummy-1',
        title: 'Laporan',
        subject: 'Pemrograman Web',
        deadline: DateTime(now.year, now.month, now.day, 23, 59),
        isDone: false,
      ),
      HomeTaskItem(
        id: 'dummy-2',
        title: 'Kuis Bab 3',
        subject: 'Machine Learning',
        deadline: DateTime(now.year, now.month, now.day + 1, 10, 0),
        isDone: false,
      ),
      HomeTaskItem(
        id: 'dummy-3',
        title: 'ERD Perpustakaan',
        subject: 'Basis Data',
        deadline: DateTime(now.year, now.month, now.day + 4, 23, 59),
        isDone: false,
      ),
    ];
  }

  Future<void> _refresh() async {
    final future = _quoteService.fetchRandomQuote();
    setState(() => _quoteFuture = future);
    await future;
  }

  void _toggleTask(HomeTaskItem task, bool? value) {
    // TODO (Checkpoint 3): panggil fungsi update isDone milik TaskProvider
    // (Orang 3), contoh: context.read<TaskProvider>().toggleDone(task.id);
    setState(() {
      _upcomingTasks = _upcomingTasks
          .map((t) => t.id == task.id ? t.copyWith(isDone: value ?? false) : t)
          .toList();
    });
  }

  void _onAddPressed() {
    // TODO (Checkpoint 3): buka form tugas milik Orang 3, contoh:
    // Navigator.push(context, MaterialPageRoute(builder: (_) => const TaskFormScreen()));
    widget.onSeeAllTasks?.call();
  }

  String _userName() {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final name = user?.displayName?.trim();
      if (name != null && name.isNotEmpty) return name;
      final email = user?.email;
      if (email != null && email.contains('@')) return email.split('@').first;
    } catch (_) {
      // Firebase belum diinisialisasi (misal saat uji tampilan) → abaikan
    }
    return 'User';
  }

  @override
  Widget build(BuildContext context) {
    final tasksToShow = _upcomingTasks.take(_maxTasksShown).toList();

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _onAddPressed,
        tooltip: 'Tambah tugas',
        child: const Icon(Icons.add, size: 30),
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            // AlwaysScrollable agar tarik-untuk-refresh tetap jalan
            // walaupun isi layar pendek.
            physics: const AlwaysScrollableScrollPhysics(),
            // Ruang bawah ekstra supaya kartu terakhir tidak tertutup FAB.
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 96),
            children: [
              _GreetingHeader(name: _userName()),
              const SizedBox(height: 28),
              _QuoteCard(future: _quoteFuture),
              const SizedBox(height: 32),

              // ---------- Jadwal Hari Ini ----------
              _SectionHeader(
                title: 'Jadwal Hari Ini',
                onSeeAll: widget.onSeeAllSchedule,
              ),
              const SizedBox(height: 12),
              if (_todaySchedules.isEmpty)
                const _EmptyState(
                  icon: Icons.event_available_outlined,
                  message: 'Tidak ada jadwal kuliah hari ini',
                )
              else
                for (final schedule in _todaySchedules) ...[
                  _ScheduleCard(item: schedule),
                  const SizedBox(height: 16),
                ],
              const SizedBox(height: 16),

              // ---------- Tugas Terdekat ----------
              _SectionHeader(
                title: 'Tugas Terdekat',
                onSeeAll: widget.onSeeAllTasks,
              ),
              const SizedBox(height: 12),
              if (tasksToShow.isEmpty)
                const _EmptyState(
                  icon: Icons.task_alt,
                  message: 'Belum ada tugas',
                )
              else
                for (final task in tasksToShow) ...[
                  _TaskCard(
                    item: task,
                    onChanged: (value) => _toggleTask(task, value),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// KOMPONEN-KOMPONEN BERANDA
// =====================================================================

class _GreetingHeader extends StatelessWidget {
  final String name;

  const _GreetingHeader({required this.name});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour >= 4 && hour < 11) return 'Selamat Pagi';
    if (hour >= 11 && hour < 15) return 'Selamat Siang';
    if (hour >= 15 && hour < 18) return 'Selamat Sore';
    return 'Selamat Malam';
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      '${_greeting()},\n$name',
      style: Theme.of(context).textTheme.headlineMedium,
    );
  }
}

class _QuoteCard extends StatelessWidget {
  final Future<Quote> future;

  const _QuoteCard({required this.future});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Kutipan Hari Ini', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 8),
          FutureBuilder<Quote>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                  ),
                );
              }
              final quote = snapshot.data ??
                  const Quote(text: 'Tetap semangat belajar!', author: 'StudyFlow');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '"${quote.text}"',
                    style: theme.textTheme.bodyLarge?.copyWith(height: 1.35),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '-${quote.author}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;

  const _SectionHeader({required this.title, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        TextButton(
          onPressed: onSeeAll,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: const Size(0, 36),
          ),
          child: const Text('Lihat Semua >'),
        ),
      ],
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  final HomeScheduleItem item;

  const _ScheduleCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final background = item.color ?? colors.surfaceContainerLow;
    // Warna teks otomatis menyesuaikan terang/gelapnya kartu
    final isDark =
        ThemeData.estimateBrightnessForColor(background) == Brightness.dark;
    final mainText = isDark ? Colors.white : colors.onSurface;
    final subText = isDark ? Colors.white70 : colors.onSurfaceVariant;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.subject,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(color: mainText),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${item.startTime}–${item.endTime}',
                  style: theme.textTheme.bodyMedium?.copyWith(color: subText),
                ),
              ),
              Text(
                item.room,
                style: theme.textTheme.bodyMedium?.copyWith(color: subText),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  final HomeTaskItem item;
  final ValueChanged<bool?> onChanged;

  const _TaskCard({required this.item, required this.onChanged});

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  /// Contoh hasil: "Hari ini, 23.59", "Besok, 10.00", "12 Mei, 23.59"
  String _formatDeadline(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(d.year, d.month, d.day);
    final diff = target.difference(today).inDays;

    final time =
        '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';

    String day;
    if (diff == 0) {
      day = 'Hari ini';
    } else if (diff == 1) {
      day = 'Besok';
    } else if (diff == -1) {
      day = 'Kemarin';
    } else {
      day = '${d.day} ${_months[d.month - 1]}';
      if (d.year != now.year) day += ' ${d.year}';
    }
    return '$day, $time';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isOverdue = !item.isDone && item.deadline.isBefore(DateTime.now());

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(4, 8, 16, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(value: item.isDone, onChanged: onChanged),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 2,
                    children: [
                      Text(
                        item.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          decoration:
                              item.isDone ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      Text(
                        '• ${item.subject}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _formatDeadline(item.deadline),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: isOverdue ? colors.error : null,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.isDone
                        ? 'Selesai'
                        : (isOverdue ? 'Terlambat' : 'Belum selesai'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isOverdue ? colors.error : colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: colors.onSurfaceVariant),
          const SizedBox(height: 8),
          Text(message, style: TextStyle(color: colors.onSurfaceVariant)),
        ],
      ),
    );
  }
}