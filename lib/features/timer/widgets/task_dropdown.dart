import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';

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
/// Widget ini memuat sendiri daftar tugas dari koleksi `users/{uid}/tasks`
/// secara read-only dengan `.orderBy('createdAt', descending: true).limit(50)`.
/// Query sengaja tidak memakai `.where()` supaya tidak memerlukan composite
/// index di Firestore dan tidak perlu provider tambahan di `app.dart`.
///
/// Kondisi yang ditangani: memuat, kosong / belum login, gagal memuat
/// (dengan tombol "Coba lagi"), dan sukses. Error tidak pernah dilempar ke UI
/// dan widget aman di-dispose saat query masih berjalan.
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
  static const String _emptyLabel = 'Belum ada tugas';
  static const String _errorLabel = 'Gagal memuat tugas';
  static const String _retryLabel = 'Coba lagi';

  List<TimerTaskOption> _options = <TimerTaskOption>[];
  TimerTaskOption? _selected;
  bool _isLoading = true;
  bool _hasError = false;

  /// Penanda permintaan terakhir agar hasil muat yang usang diabaikan.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  CollectionReference<Map<String, dynamic>> _tasksRef(String uid) {
    return FirebaseFirestore.instance
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection(AppConstants.tasksCollection);
  }

  /// Memuat tugas sekali jalan (dipanggil saat [initState] atau saat retry).
  Future<void> _loadTasks() async {
    final int requestId = ++_requestId;
    if (!_isLoading) {
      setState(() {
        _isLoading = true;
        _hasError = false;
      });
    }

    try {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        if (!mounted || requestId != _requestId) return;
        setState(() {
          _options = <TimerTaskOption>[];
          _selected = null;
          _isLoading = false;
          _hasError = false;
        });
        return;
      }

      final QuerySnapshot<Map<String, dynamic>> snapshot =
          await _tasksRef(user.uid)
              .orderBy('createdAt', descending: true)
              .limit(50)
              .get();
      if (!mounted || requestId != _requestId) return;

      final List<TimerTaskOption> options = <TimerTaskOption>[
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in snapshot.docs)
          _optionFromDocument(doc),
      ];
      setState(() {
        _options = options;
        _selected = _findSelectedById(options, _selected?.id);
        _isLoading = false;
        _hasError = false;
      });
    } catch (error) {
      debugPrint('TaskDropdown gagal memuat tugas: $error');
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _options = <TimerTaskOption>[];
        _selected = null;
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  TimerTaskOption _optionFromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data();
    final Object? rawTitle = data['title'];
    final Object? rawSubject = data['subject'];
    return TimerTaskOption(
      id: doc.id,
      title: rawTitle is String ? rawTitle : '',
      subject: rawSubject is String ? rawSubject : '',
    );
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

  List<DropdownMenuItem<TimerTaskOption?>> _buildItems() {
    return <DropdownMenuItem<TimerTaskOption?>>[
      const DropdownMenuItem<TimerTaskOption?>(
        value: null,
        child: Text(_noTaskLabel),
      ),
      for (final TimerTaskOption option in _options)
        DropdownMenuItem<TimerTaskOption?>(
          value: option,
          child: Text(option.label, overflow: TextOverflow.ellipsis),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool showEmptyHint = !_isLoading && !_hasError && _options.isEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DropdownButtonFormField<TimerTaskOption?>(
          initialValue: _selected,
          isExpanded: true,
          menuMaxHeight: 320,
          decoration: const InputDecoration(
            labelText: 'Tugas (opsional)',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          items: _buildItems(),
          onChanged: widget.enabled ? _handleChanged : null,
        ),
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        if (_hasError)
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
                  onPressed: _loadTasks,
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
