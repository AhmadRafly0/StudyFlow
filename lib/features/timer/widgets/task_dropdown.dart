import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/task_model.dart';
import '../../../services/auth_service.dart';
import '../../tasks/providers/task_provider.dart';

/// Pilihan tugas yang sedang dikerjakan (opsional).
class TimerTaskOption {
  const TimerTaskOption({
    required this.id,
    required this.title,
    this.subject = '',
  });

  final String id;
  final String title;
  final String subject;

  /// Label tampilan: 'Judul — Mata Kuliah'.
  String get label {
    final judul = title.trim().isEmpty ? 'Tanpa judul' : title.trim();
    final mapel = subject.trim();
    return mapel.isEmpty ? judul : '$judul — $mapel';
  }
}

/// Dropdown tugas yang sedang dikerjakan (opsional).
///
/// Daftar tugas dibaca dari [TaskProvider] — sumber data yang sama dengan
/// halaman Tugas — lewat stream Firestore, sehingga tugas yang baru dibuat,
/// diubah, atau dihapus di halaman Tugas langsung ikut terbarui di sini tanpa
/// perlu membuka ulang layar timer.
///
/// Bila [TaskProvider] / [AuthService] belum tersedia (misalnya pada widget
/// test tanpa Firebase), dropdown tetap tampil dalam keadaan kosong dan tidak
/// pernah melempar error ke UI.
class TaskDropdown extends StatefulWidget {
  const TaskDropdown({
    super.key,
    required this.onChanged,
    this.enabled = true,
  });

  /// Dipanggil saat pilihan berubah. `null` berarti tanpa tugas.
  final ValueChanged<TimerTaskOption?> onChanged;

  /// Saat timer berjalan, dropdown dikunci.
  final bool enabled;

  @override
  State<TaskDropdown> createState() => _TaskDropdownState();
}

class _TaskDropdownState extends State<TaskDropdown> {
  static const String _noTaskLabel = 'Tanpa tugas (opsional)';
  static const String _emptyLabel =
      'Belum ada tugas. Tambahkan dulu di halaman Tugas.';
  static const String _errorLabel = 'Gagal memuat tugas';
  static const String _retryLabel = 'Coba lagi';

  TaskProvider? _provider;
  String? _uid;
  Stream<List<TimerTaskOption>>? _stream;
  TimerTaskOption? _selected;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindTaskStream();
  }

  /// Ambil [TaskProvider] + uid user aktif, lalu buat stream daftar tugas.
  ///
  /// Aman bila provider belum tersedia (test / halaman di luar MultiProvider):
  /// stream dibiarkan null dan dropdown tampil kosong.
  void _bindTaskStream() {
    final TaskProvider? provider = _readProvider<TaskProvider>();
    final AuthService? auth = _readProvider<AuthService>();
    final String? uid = auth?.currentUser?.uid;

    if (provider == null || uid == null || uid.isEmpty) {
      _provider = provider;
      _uid = uid;
      _stream = null;
      return;
    }

    if (provider == _provider && uid == _uid && _stream != null) return;

    _provider = provider;
    _uid = uid;
    _stream = _tasksStream(provider, uid);
  }

  T? _readProvider<T>() {
    try {
      return context.read<T>();
    } on ProviderNotFoundException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Stream<List<TimerTaskOption>> _tasksStream(TaskProvider provider, String uid) {
    return provider.tasksFor(uid).map(
          (tasks) => tasks.map(_toOption).toList(growable: false),
        );
  }

  TimerTaskOption _toOption(TaskModel task) {
    return TimerTaskOption(
      id: task.id,
      title: task.title,
      subject: task.subject,
    );
  }

  void _retry() {
    final TaskProvider? provider = _provider;
    final String? uid = _uid;
    if (provider == null || uid == null) {
      setState(() {});
      return;
    }
    // Paksa provider membuat stream baru agar listener lama yang error
    // benar-benar diganti.
    provider.refresh();
    setState(() {
      _stream = _tasksStream(provider, uid);
    });
  }

  TimerTaskOption? _findSelectedById(
    List<TimerTaskOption> options,
    String? id,
  ) {
    if (id == null) return null;
    for (final TimerTaskOption option in options) {
      if (option.id == id) return option;
    }
    return null;
  }

  void _handleChanged(TimerTaskOption? option) {
    if (!mounted) return;
    setState(() {
      _selected = option;
    });
    widget.onChanged(option);
  }

  List<DropdownMenuItem<TimerTaskOption?>> _buildItems(
    List<TimerTaskOption> options,
  ) {
    return <DropdownMenuItem<TimerTaskOption?>>[
      const DropdownMenuItem<TimerTaskOption?>(
        value: null,
        child: Text(_noTaskLabel),
      ),
      for (final TimerTaskOption option in options)
        DropdownMenuItem<TimerTaskOption?>(
          value: option,
          child: Text(option.label, overflow: TextOverflow.ellipsis),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Stream<List<TimerTaskOption>>? stream = _stream;

    if (stream == null) {
      return _buildContent(
        context,
        theme,
        const <TimerTaskOption>[],
        isLoading: false,
        hasError: false,
      );
    }

    return StreamBuilder<List<TimerTaskOption>>(
      stream: stream,
      builder: (context, snapshot) {
        return _buildContent(
          context,
          theme,
          snapshot.data ?? const <TimerTaskOption>[],
          isLoading: snapshot.connectionState == ConnectionState.waiting,
          hasError: snapshot.hasError,
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    ThemeData theme,
    List<TimerTaskOption> options, {
    required bool isLoading,
    required bool hasError,
  }) {
    final bool showEmptyHint = !isLoading && !hasError && options.isEmpty;
    final TimerTaskOption? selected = _findSelectedById(options, _selected?.id);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DropdownButtonFormField<TimerTaskOption?>(
          initialValue: selected,
          isExpanded: true,
          menuMaxHeight: 320,
          decoration: const InputDecoration(
            labelText: 'Tugas (opsional)',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          items: _buildItems(options),
          onChanged: widget.enabled ? _handleChanged : null,
        ),
        if (isLoading)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _errorLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _retry,
                  child: const Text(_retryLabel),
                ),
              ],
            ),
          ),
        if (showEmptyHint)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
            child: Text(
              _emptyLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}
