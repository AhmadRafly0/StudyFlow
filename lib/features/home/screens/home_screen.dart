import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/schedule_model.dart';
import '../../../models/task_model.dart';
import '../../../services/auth_service.dart';
import '../../../services/quote_service.dart';
import '../../schedule/providers/schedule_provider.dart';
import '../../tasks/providers/task_provider.dart';
import '../../tasks/screens/task_form_screen.dart';

// =====================================================================
// LAYAR BERANDA
// =====================================================================

class HomeScreen extends StatefulWidget {
  /// Dipanggil saat "Lihat Semua" di bagian jadwal ditekan.
  final VoidCallback? onSeeAllSchedule;

  /// Dipanggil saat "Lihat Semua" di bagian tugas ditekan,
  /// juga dipakai sebagai fallback tombol (+) bila provider belum tersedia.
  final VoidCallback? onSeeAllTasks;

  /// Penyedia waktu opsional untuk pengujian deterministik.
  final DateTime Function()? nowProvider;

  /// Layanan kutipan opsional untuk pengujian.
  final QuoteService? quoteService;

  const HomeScreen({
    super.key,
    this.onSeeAllSchedule,
    this.onSeeAllTasks,
    this.nowProvider,
    this.quoteService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final QuoteService _quoteService;
  late Future<Quote> _quoteFuture;
  final Set<String> _updatingTaskIds = <String>{};

  static const int _maxTasksShown = 3;

  static T? _readOptional<T>(BuildContext context) {
    try {
      return context.read<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  static T? _watchOptional<T>(BuildContext context) {
    try {
      return context.watch<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  DateTime _now() => (widget.nowProvider ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _quoteService = widget.quoteService ?? QuoteService();
    _quoteFuture = _quoteService.fetchRandomQuote();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _readOptional<ScheduleProvider>(context)?.startListening();
    });
  }

  Future<void> _refresh() async {
    final quoteFuture = _quoteService.fetchRandomQuote();
    setState(() {
      _quoteFuture = quoteFuture;
    });

    final scheduleFuture = _readOptional<ScheduleProvider>(
      context,
    )?.startListening(force: true);
    _readOptional<TaskProvider>(context)?.refresh();

    await Future.wait<void>([
      quoteFuture.then((_) {}),
      ?scheduleFuture,
    ]);
  }

  void _showSnackBar(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  Future<void> _toggleTask(String uid, TaskModel task, bool isDone) async {
    final taskProvider = _readOptional<TaskProvider>(context);
    if (taskProvider == null || _updatingTaskIds.contains(task.id)) return;

    setState(() => _updatingTaskIds.add(task.id));
    try {
      await taskProvider.setTaskDone(
        uid: uid,
        taskId: task.id,
        isDone: isDone,
      );
      if (!mounted) return;
      if (isDone) {
        _showSnackBar(
          'Tugas "${task.title}" ditandai selesai',
          action: SnackBarAction(
            label: 'Batal',
            onPressed: () {
              if (!mounted) return;
              _toggleTask(uid, task, false);
            },
          ),
        );
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        _showSnackBar(
          'Gagal mengubah status tugas: ${error.message ?? error.code}',
        );
      }
    } on StateError catch (error) {
      if (mounted) {
        _showSnackBar('Gagal mengubah status tugas: ${error.message}');
      }
    } catch (error) {
      if (mounted) {
        _showSnackBar('Gagal mengubah status tugas: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _updatingTaskIds.remove(task.id));
      }
    }
  }

  void _onAddPressed() {
    final authService = _readOptional<AuthService>(context);
    final taskProvider = _readOptional<TaskProvider>(context);
    if (authService != null && taskProvider != null) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const TaskFormScreen()),
      );
      return;
    }
    widget.onSeeAllTasks?.call();
  }

  User? _currentUser(AuthService? authService) {
    if (authService != null) return authService.currentUser;
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      // Firebase belum diinisialisasi (misal saat uji tampilan) -> abaikan
      return null;
    }
  }

  String _userName(AuthService? authService) {
    final user = _currentUser(authService);
    final name = user?.displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final email = user?.email?.trim();
    if (email != null && email.contains('@')) {
      final prefix = email.split('@').first.trim();
      if (prefix.isNotEmpty) return prefix;
    }
    return 'User';
  }

  Widget _buildScheduleSection(
    ScheduleProvider? scheduleProvider,
    DateTime now,
  ) {
    if (scheduleProvider == null) {
      return const _EmptyState(
        icon: Icons.event_available_outlined,
        message: 'Tidak ada jadwal kuliah hari ini',
      );
    }

    final todaySchedules =
        List<ScheduleModel>.of(scheduleProvider.getSchedulesByDay(now.weekday))
          ..sort((a, b) => a.startTime.compareTo(b.startTime));

    if (scheduleProvider.isLoading && todaySchedules.isEmpty) {
      return const _SectionLoading(key: Key('home-schedule-loading'));
    }

    if (scheduleProvider.errorMessage != null) {
      return _SectionError(
        key: const Key('home-schedule-error'),
        message: scheduleProvider.errorMessage!,
        onRetry: () => scheduleProvider.startListening(force: true),
      );
    }

    if (todaySchedules.isEmpty) {
      return const _EmptyState(
        icon: Icons.event_available_outlined,
        message: 'Tidak ada jadwal kuliah hari ini',
      );
    }

    return Column(
      children: [
        for (var i = 0; i < todaySchedules.length; i++) ...[
          if (i > 0) const SizedBox(height: 16),
          _ScheduleCard(item: todaySchedules[i]),
        ],
      ],
    );
  }

  Widget _buildTasksSection(
    TaskProvider? taskProvider,
    String? uid,
    DateTime now,
  ) {
    if (taskProvider == null || uid == null || uid.isEmpty) {
      return const _EmptyState(
        icon: Icons.task_alt,
        message: 'Belum ada tugas',
      );
    }

    return StreamBuilder<List<TaskModel>>(
      stream: taskProvider.tasksFor(uid),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _SectionError(
            key: const Key('home-tasks-error'),
            message: 'Gagal memuat tugas: ${snapshot.error}',
            onRetry: taskProvider.refresh,
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const _SectionLoading(key: Key('home-tasks-loading'));
        }

        final allTasks = snapshot.data ?? const <TaskModel>[];
        final pendingTasks = allTasks.where((task) => !task.isDone).toList()
          ..sort((a, b) => a.deadline.compareTo(b.deadline));
        final tasksToShow = pendingTasks.take(_maxTasksShown).toList();

        if (tasksToShow.isEmpty) {
          return _EmptyState(
            icon: allTasks.isEmpty
                ? Icons.task_alt
                : Icons.check_circle_outline,
            message: allTasks.isEmpty
                ? 'Belum ada tugas'
                : 'Semua tugas sudah selesai',
          );
        }

        return Column(
          children: [
            for (var i = 0; i < tasksToShow.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _TaskCard(
                item: tasksToShow[i],
                now: now,
                isBusy: _updatingTaskIds.contains(tasksToShow[i].id),
                onChanged: (value) => _toggleTask(
                  uid,
                  tasksToShow[i],
                  value ?? !tasksToShow[i].isDone,
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = _now();
    final authService = _readOptional<AuthService>(context);
    final scheduleProvider = _watchOptional<ScheduleProvider>(context);
    final taskProvider = _watchOptional<TaskProvider>(context);
    final uid = _currentUser(authService)?.uid;

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        heroTag: 'home-add-fab',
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
              _GreetingHeader(name: _userName(authService), now: now),
              const SizedBox(height: 28),
              _QuoteCard(future: _quoteFuture),
              const SizedBox(height: 32),

              // ---------- Jadwal Hari Ini ----------
              _SectionHeader(
                title: 'Jadwal Hari Ini',
                onSeeAll: widget.onSeeAllSchedule,
              ),
              const SizedBox(height: 12),
              _buildScheduleSection(scheduleProvider, now),
              const SizedBox(height: 32),

              // ---------- Tugas Terdekat ----------
              _SectionHeader(
                title: 'Tugas Terdekat',
                onSeeAll: widget.onSeeAllTasks,
              ),
              const SizedBox(height: 12),
              _buildTasksSection(taskProvider, uid, now),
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
  final DateTime now;

  const _GreetingHeader({required this.name, required this.now});

  String _greeting() {
    final hour = now.hour;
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
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kutipan Hari Ini',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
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
              final quote =
                  snapshot.data ??
                  const Quote(
                    text: 'Tetap semangat belajar!',
                    author: 'StudyFlow',
                  );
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
  final ScheduleModel item;

  const _ScheduleCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final categories = AppCategoryColors.of(context);

    final accentColor = item.color == 0 ? colors.primary : Color(item.color);
    final room = item.room.trim();
    final roomLabel = room.isEmpty ? 'Ruangan belum ditentukan' : room;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 5,
              decoration: BoxDecoration(
                color: accentColor,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(12),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 16, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: categories.scheduleContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.calendar_today_outlined,
                            size: 15,
                            color: categories.scheduleOnContainer,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.subject,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: colors.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 14,
                          color: colors.secondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${item.startTime}–${item.endTime}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            roomLabel,
                            textAlign: TextAlign.end,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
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

class _TaskCard extends StatelessWidget {
  final TaskModel item;
  final DateTime now;
  final bool isBusy;
  final ValueChanged<bool?> onChanged;

  const _TaskCard({
    required this.item,
    required this.now,
    required this.isBusy,
    required this.onChanged,
  });

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  /// Contoh hasil: "Hari ini, 23.59", "Besok, 10.00", "12 Mei, 23.59"
  String _formatDeadline(DateTime d) {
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
    final categories = AppCategoryColors.of(context);
    final isOverdue = !item.isDone && item.deadline.isBefore(now);
    final subject = item.subject.trim();

    final (statusBg, statusFg, statusText) = item.isDone
        ? (categories.focusContainer, categories.focusOnContainer, 'Selesai')
        : isOverdue
        ? (categories.tasksContainer, categories.tasksOnContainer, 'Terlambat')
        : (
            colors.surfaceContainerLow,
            colors.onSurfaceVariant,
            'Belum selesai',
          );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(4, 8, 16, 12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(value: item.isDone, onChanged: isBusy ? null : onChanged),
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
                          decoration: item.isDone
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      if (subject.isNotEmpty)
                        Text(
                          '• $subject',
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
                      color: isOverdue ? colors.error : colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      statusText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: statusFg,
                        fontWeight: FontWeight.w600,
                      ),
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

class _SectionLoading extends StatelessWidget {
  const _SectionLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      ),
    );
  }
}

class _SectionError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _SectionError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(Icons.error_outline, size: 28, color: colors.error),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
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
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: colors.secondary),
          const SizedBox(height: 8),
          Text(message, style: TextStyle(color: colors.onSurfaceVariant)),
        ],
      ),
    );
  }
}
