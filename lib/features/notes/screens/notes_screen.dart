import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/note_model.dart';
import '../providers/note_provider.dart';
import 'note_form_screen.dart';
import 'note_detail_screen.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final TextEditingController _searchController = TextEditingController();

  String _selectedSubject = 'Semua';

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<NoteProvider>().listenToNotes();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openForm({NoteModel? note}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NoteFormScreen(note: note)),
    );
  }

  Future<void> _openDetail(NoteModel note) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NoteDetailScreen(note: note)),
    );
  }

  Future<void> _deleteNote(NoteModel note) async {
    final colors = Theme.of(context).colorScheme;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus catatan?'),
        content: Text('Catatan "${note.title}" akan dihapus secara permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await context.read<NoteProvider>().deleteNote(note.id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Catatan berhasil dihapus.')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menghapus catatan: $e')));
    }
  }

  String _formatDate(DateTime date) {
    return DateFormat('dd-MM-yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Catatan')),
      body: Consumer<NoteProvider>(
        builder: (context, provider, child) {
          final notes = provider.notes;

          final subjects =
              notes
                  .map((note) => note.subject)
                  .where((subject) => subject.isNotEmpty)
                  .toSet()
                  .toList()
                ..sort();

          final filteredNotes = notes.where((note) {
            final query = _searchController.text.toLowerCase();

            final matchesSearch = note.title.toLowerCase().contains(query);

            final matchesSubject =
                _selectedSubject == 'Semua' || note.subject == _selectedSubject;

            return matchesSearch && matchesSubject;
          }).toList();

          return provider.isLoading
              ? const Center(child: CircularProgressIndicator())
              : provider.errorMessage != null
              ? _buildError(provider)
              : _buildContent(notes, filteredNotes, subjects);
        },
      ),
    );
  }

  Widget _buildError(NoteProvider provider) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: colors.error),
            const SizedBox(height: 12),
            Text(
              provider.errorMessage!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: provider.listenToNotes,
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    List<NoteModel> notes,
    List<NoteModel> filteredNotes,
    List<String> subjects,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final subjectCount = notes
        .map((note) => note.subject)
        .where((subject) => subject.isNotEmpty)
        .toSet()
        .length;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            children: [
              Text(
                'KULIAH / CATATAN',
                style: theme.textTheme.labelMedium?.copyWith(
                  letterSpacing: 1,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),

              Text('Catatan belajar', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 6),

              Text(
                '${notes.length} catatan · $subjectCount mata kuliah',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),

              // Pencarian catatan
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Cari judul catatan',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close),
                        )
                      : null,
                  filled: true,
                  fillColor: colors.surfaceContainerLowest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.outlineVariant),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Filter mata kuliah
              DropdownButtonFormField<String>(
                initialValue: _selectedSubject,
                isExpanded: true,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: colors.surfaceContainerLowest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.outlineVariant),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                items: [
                  const DropdownMenuItem(
                    value: 'Semua',
                    child: Text('Mata kuliah: Semua'),
                  ),
                  ...subjects.map(
                    (subject) =>
                        DropdownMenuItem(value: subject, child: Text(subject)),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedSubject = value);
                  }
                },
              ),

              const SizedBox(height: 28),

              Text(
                'TERAKHIR DIPERBARUI',
                style: theme.textTheme.labelMedium?.copyWith(
                  letterSpacing: 1,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),

              if (filteredNotes.isEmpty)
                _buildEmptyState(notes.isEmpty)
              else
                ...filteredNotes.map(_buildNoteCard),
            ],
          ),
        ),

        // Tombol tambah catatan
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          color: theme.scaffoldBackgroundColor,
          child: SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('Tambah catatan'),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNoteCard(NoteModel note) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final categories = AppCategoryColors.of(context);

    return Card(
      color: colors.surfaceContainerLowest,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openDetail(note),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(note.title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: categories.notesContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  note.subject,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: categories.notesOnContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 10),

              Text(
                note.content,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      _formatDate(note.updatedAt),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _openForm(note: note),
                    child: const Text('Edit'),
                  ),
                  TextButton(
                    onPressed: () => _deleteNote(note),
                    child: Text('Hapus', style: TextStyle(color: colors.error)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool noNotes) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Column(
        children: [
          Icon(
            Icons.sticky_note_2_outlined,
            size: 55,
            color: colors.secondary,
          ),
          const SizedBox(height: 12),
          Text(
            noNotes ? 'Belum ada catatan' : 'Catatan tidak ditemukan',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 5),
          Text(
            noNotes
                ? 'Mulai buat rangkuman materi kuliahmu.'
                : 'Coba kata kunci atau filter lainnya.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
