import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/session_model.dart';
import '../providers/pomodoro_provider.dart';
import '../providers/session_provider.dart';
import '../timer_utils.dart';
import '../widgets/task_dropdown.dart';

/// Layar timer Pomodoro: hitung mundur fokus & istirahat dengan durasi yang
/// bisa diatur pengguna, tombol Mulai/Jeda/Stop/Ulang, pilihan tugas, dan
/// riwayat sesi belajar.
///
/// Layar ini dipasang sebagai salah satu tab di `MainNavigation`
/// (`IndexedStack`). [PomodoroProvider] dibuat lokal lewat
/// [ChangeNotifierProvider] di layar ini (bukan di `app.dart`) sehingga
/// hitung mundur tetap aktif saat pengguna berpindah tab dan baru di-dispose
/// ketika `MainNavigation` ditutup (misalnya saat logout).
class TimerScreen extends StatelessWidget {
  const TimerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PomodoroProvider>(
      create: (_) => PomodoroProvider(),
      child: const _TimerView(),
    );
  }
}

class _TimerView extends StatefulWidget {
  const _TimerView();

  @override
  State<_TimerView> createState() => _TimerViewState();
}

class _TimerViewState extends State<_TimerView> {
  late final PomodoroProvider _pomodoro;
  TimerTaskOption? _selectedTask;

  @override
  void initState() {
    super.initState();
    _pomodoro = context.read<PomodoroProvider>();
    _pomodoro.onFocusCompleted = _handleFocusCompleted;

    // Riwayat sesi didengarkan sekali saat layar timer dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SessionProvider>().startListening();
    });
  }

  @override
  void dispose() {
    // Lepas handler supaya provider yang sudah dibuang tidak memanggil UI.
    _pomodoro.onFocusCompleted = null;
    super.dispose();
  }

  /// Saat fase fokus selesai secara alami: simpan sesi belajar ke Firestore
  /// lalu beri umpan balik lewat SnackBar.
  Future<void> _handleFocusCompleted(PomodoroCompletion completion) async {
    await _saveCompletedFocus(
      completion,
      successMessage: 'Sesi fokus selesai. Durasi belajar tersimpan.',
    );
  }

  /// Simpan sesi fokus (selesai alami maupun dihentikan lewat Stop) ke
  /// Firestore, lalu beri umpan balik lewat SnackBar.
  Future<void> _saveCompletedFocus(
    PomodoroCompletion completion, {
    required String successMessage,
  }) async {
    if (!mounted) return;

    // Ambil provider sebelum `await` supaya tidak memakai BuildContext setelah
    // celah async (menghindari lint use_build_context_synchronously).
    final sessionProvider = context.read<SessionProvider>();
    final title = _selectedTask?.title ?? AppConstants.defaultSessionTitle;
    final taskId = _selectedTask?.id ?? '';

    var durationMinutes = completion.duration.inMinutes;
    if (durationMinutes < 1 && completion.duration.inSeconds > 0) {
      durationMinutes = 1;
    }

    final savedId = await sessionProvider.recordCompletedFocus(
      startedAt: completion.startedAt,
      completedAt: completion.completedAt,
      durationMinutes: durationMinutes,
      durationSeconds: completion.duration.inSeconds,
      taskId: taskId,
      title: title,
    );
    if (!mounted) return;

    if (savedId != null) {
      _showSnackBar(successMessage);
    } else {
      _showSnackBar('Gagal menyimpan sesi belajar. Coba lagi.');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Dialog untuk mengatur berapa lama fase fokus dan istirahat.
  Future<void> _editDurations(PomodoroProvider pomodoro) async {
    final result = await showDialog<({int focus, int rest})>(
      context: context,
      builder: (_) => _DurationDialog(
        initialFocusMinutes: pomodoro.focusDuration.inMinutes,
        initialBreakMinutes: pomodoro.breakDuration.inMinutes,
      ),
    );
    if (result == null) return;

    final changed = pomodoro.setDurations(
      focus: Duration(minutes: result.focus),
      breakTime: Duration(minutes: result.rest),
    );
    if (!mounted) return;
    if (changed) {
      _showSnackBar(
        'Durasi diperbarui: ${result.focus} menit fokus, '
        '${result.rest} menit istirahat.',
      );
    }
  }

  /// Tombol Stop: hentikan sesi sekarang juga. Bila fase fokus sudah berjalan
  /// minimal 1 menit, minta konfirmasi lalu simpan durasi yang sudah berjalan.
  Future<void> _onStopPressed(PomodoroProvider pomodoro) async {
    final wasFocus = pomodoro.phase == PomodoroPhase.focus;
    final elapsedMinutes = pomodoro.elapsedInPhase.inMinutes;

    if (wasFocus && elapsedMinutes >= 1) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Hentikan Sesi?'),
          content: Text(
            'Sesi fokus $elapsedMinutes menit akan dihentikan dan durasinya '
            'disimpan ke riwayat belajar.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Stop & Simpan'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    final completion = pomodoro.stop();
    if (!mounted) return;

    if (completion == null) {
      _showSnackBar(
        wasFocus
            ? 'Timer dihentikan. Sesi terlalu singkat, belum disimpan.'
            : 'Istirahat dihentikan. Siap untuk sesi fokus berikutnya.',
      );
      return;
    }

    if (completion.duration.inMinutes < 1) {
      _showSnackBar(
        'Timer dihentikan. Sesi terlalu singkat (di bawah 1 menit), '
        'belum disimpan.',
      );
      return;
    }

    await _saveCompletedFocus(
      completion,
      successMessage: 'Sesi dihentikan. Durasi belajar tersimpan.',
    );
  }

  Future<void> _editTitle(SessionModel session) async {
    final provider = context.read<SessionProvider>();
    final controller = TextEditingController(text: session.title);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ubah Judul Sesi'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Judul (mis. nama mata pelajaran)',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;
    try {
      await provider.renameSession(session.id, result);
    } catch (_) {
      if (mounted) _showSnackBar('Gagal menyimpan judul. Coba lagi.');
    }
  }

  Future<void> _confirmDelete(SessionModel session) async {
    final provider = context.read<SessionProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Sesi?'),
        content: Text('Sesi "${session.title}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await provider.deleteSession(session.id);
    } catch (_) {
      if (mounted) _showSnackBar('Gagal menghapus sesi. Coba lagi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pomodoro = context.watch<PomodoroProvider>();
    final sessions = context.watch<SessionProvider>().sessions;
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');

    return Scaffold(
      appBar: AppBar(title: const Text('Timer Belajar')),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              sliver: SliverToBoxAdapter(
                child: _buildTimerCard(context, pomodoro),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Text('Riwayat Sesi', style: theme.textTheme.titleMedium),
                    const Spacer(),
                    Text(
                      '${sessions.length} sesi',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            if (sessions.isEmpty)
              SliverToBoxAdapter(child: _buildEmptyHistory(context))
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _buildSessionTile(
                      context,
                      sessions[index],
                      dateFormat,
                    ),
                    childCount: sessions.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimerCard(BuildContext context, PomodoroProvider pomodoro) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isFocus = pomodoro.phase == PomodoroPhase.focus;
    final accent = isFocus ? scheme.primary : scheme.tertiary;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isFocus ? Icons.center_focus_strong : Icons.local_cafe,
                  size: 20,
                  color: accent,
                ),
                const SizedBox(width: 8),
                Text(
                  isFocus ? 'Waktu Fokus' : 'Waktu Istirahat',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _formatCountdown(pomodoro.remaining),
                style: theme.textTheme.displayLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: pomodoro.progress,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
              backgroundColor: scheme.surfaceContainerHighest,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _statusLabel(pomodoro),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  '${(pomodoro.progress * 100).round()}%',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Durasi: ${pomodoro.focusDuration.inMinutes} menit fokus • '
              '${pomodoro.breakDuration.inMinutes} menit istirahat',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            _buildControls(context, pomodoro),
            const SizedBox(height: 16),
            TaskDropdown(
              enabled: !pomodoro.isRunning,
              onChanged: (option) => setState(() => _selectedTask = option),
            ),
          ],
        ),
      ),
    );
  }

  /// Tombol Mulai/Lanjut, Jeda, Stop (baris utama), Ulang, dan Atur Durasi.
  ///
  /// Pada layar sempit tombol Mulai dibuat selebar kartu dan tombol lain
  /// berbagi baris agar label tidak terpotong.
  Widget _buildControls(BuildContext context, PomodoroProvider pomodoro) {
    final theme = Theme.of(context);
    final filledStyle = FilledButton.styleFrom(
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      textStyle: theme.textTheme.labelLarge,
    );
    final outlinedStyle = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      textStyle: theme.textTheme.labelLarge,
    );
    final stopStyle = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      textStyle: theme.textTheme.labelLarge,
      foregroundColor: theme.colorScheme.error,
      disabledForegroundColor:
          theme.colorScheme.onSurface.withValues(alpha: 0.38),
    );

    final startButton = FilledButton.icon(
      onPressed: (pomodoro.isRunning || pomodoro.isFinished)
          ? null
          : pomodoro.start,
      icon: const Icon(Icons.play_arrow),
      label: Text(pomodoro.isPaused ? 'Lanjut' : 'Mulai'),
      style: filledStyle,
    );
    final pauseButton = OutlinedButton.icon(
      onPressed: pomodoro.isRunning ? pomodoro.pause : null,
      icon: const Icon(Icons.pause),
      label: const Text('Jeda'),
      style: outlinedStyle,
    );
    final stopButton = OutlinedButton.icon(
      onPressed: pomodoro.canStop ? () => _onStopPressed(pomodoro) : null,
      icon: const Icon(Icons.stop_circle_outlined),
      label: const Text('Stop'),
      style: stopStyle,
    );
    final resetButton = OutlinedButton(
      onPressed: pomodoro.reset,
      style: outlinedStyle,
      child: const Text('Ulang'),
    );
    final durationButton = OutlinedButton(
      onPressed: (pomodoro.isRunning || pomodoro.isPaused)
          ? null
          : () => _editDurations(pomodoro),
      style: outlinedStyle,
      child: const Text('Atur Durasi'),
    );

    final secondaryRow = Row(
      children: [
        Expanded(child: resetButton),
        const SizedBox(width: 8),
        Expanded(child: durationButton),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 360) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              startButton,
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: pauseButton),
                  const SizedBox(width: 8),
                  Expanded(child: stopButton),
                ],
              ),
              const SizedBox(height: 8),
              secondaryRow,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: startButton),
                const SizedBox(width: 8),
                Expanded(child: pauseButton),
                const SizedBox(width: 8),
                Expanded(child: stopButton),
              ],
            ),
            const SizedBox(height: 8),
            secondaryRow,
          ],
        );
      },
    );
  }

  Widget _buildEmptyHistory(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 48),
      child: Column(
        children: [
          Icon(
            Icons.history_toggle_off,
            size: 40,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            'Belum ada sesi. Selesaikan satu sesi fokus untuk merekam '
            'riwayat belajar.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionTile(
    BuildContext context,
    SessionModel session,
    DateFormat dateFormat,
  ) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.secondaryContainer,
          child: Icon(
            Icons.menu_book_outlined,
            color: theme.colorScheme.onSecondaryContainer,
          ),
        ),
        title: Text(
          session.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${dateFormat.format(session.date)}  •  '
          '${formatSeconds(session.durationSeconds)}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Ubah judul',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _editTitle(session),
            ),
            IconButton(
              tooltip: 'Hapus',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmDelete(session),
            ),
          ],
        ),
      ),
    );
  }

  /// Label status singkat untuk pengguna.
  String _statusLabel(PomodoroProvider pomodoro) {
    if (pomodoro.isRunning) return 'Sedang berjalan';
    if (pomodoro.isPaused) return 'Dijeda';
    if (pomodoro.isFinished) return 'Selesai';
    return pomodoro.phase == PomodoroPhase.focus
        ? 'Siap memulai sesi fokus'
        : 'Siap memulai istirahat';
  }

  /// Format sisa [duration] menjadi 'MM:SS' (atau 'HH:MM:SS' bila durasi
  /// yang diatur pengguna satu jam atau lebih).
  String _formatCountdown(Duration duration) {
    final milliseconds = duration.inMilliseconds;
    final totalSeconds = milliseconds <= 0 ? 0 : (milliseconds + 999) ~/ 1000;
    final formatted = formatDuration(Duration(seconds: totalSeconds));
    final parts = formatted.split(':');
    if (parts.length != 3 || parts.first != '00') return formatted;
    return '${parts[1]}:${parts[2]}';
  }
}

/// Dialog pengaturan durasi fokus & istirahat.
///
/// Controller dimiliki oleh [State] dialog supaya baru di-dispose setelah route
/// dialog benar-benar dilepas, bukan saat animasi tutup dialog masih berjalan.
class _DurationDialog extends StatefulWidget {
  const _DurationDialog({
    required this.initialFocusMinutes,
    required this.initialBreakMinutes,
  });

  final int initialFocusMinutes;
  final int initialBreakMinutes;

  @override
  State<_DurationDialog> createState() => _DurationDialogState();
}

class _DurationDialogState extends State<_DurationDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _focusController =
      TextEditingController(text: '${widget.initialFocusMinutes}');
  late final TextEditingController _breakController =
      TextEditingController(text: '${widget.initialBreakMinutes}');

  @override
  void dispose() {
    _focusController.dispose();
    _breakController.dispose();
    super.dispose();
  }

  /// Validasi input menit (1 - 180 menit).
  String? _validateMinutes(String? value) {
    final text = value?.trim() ?? '';
    final minutes = int.tryParse(text);
    if (minutes == null) return 'Isi angka menit';
    if (minutes < 1 || minutes > 180) return 'Isi 1 - 180 menit';
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop((
      focus: int.parse(_focusController.text.trim()),
      rest: int.parse(_breakController.text.trim()),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Atur Durasi Timer'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _focusController,
              autofocus: true,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Durasi fokus (menit)',
                helperText: '1 - 180 menit',
                border: OutlineInputBorder(),
              ),
              validator: _validateMinutes,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _breakController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Durasi istirahat (menit)',
                helperText: '1 - 180 menit',
                border: OutlineInputBorder(),
              ),
              validator: _validateMinutes,
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
