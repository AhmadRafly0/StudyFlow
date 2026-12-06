import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/task_model.dart';
import '../../../services/auth_service.dart';
import '../providers/task_provider.dart';
import '../task_formatters.dart';

class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({super.key, this.task});

  final TaskModel? task;

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _subjectController;
  late DateTime _deadline;
  late String _priority;
  late bool _isDone;
  bool _isSaving = false;

  bool get _isEditing => widget.task != null;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.task?.title ?? '');
    _subjectController = TextEditingController(
      text: widget.task?.subject ?? '',
    );
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    _deadline =
        widget.task?.deadline ??
        DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 23, 59);
    final taskPriority = widget.task?.priority;
    _priority =
        const [
          TaskPriority.low,
          TaskPriority.medium,
          TaskPriority.high,
        ].contains(taskPriority)
        ? taskPriority!
        : TaskPriority.medium;
    _isDone = widget.task?.isDone ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subjectController.dispose();
    super.dispose();
  }

  void _showError(String action, String detail) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$action: $detail')));
  }

  static AuthService? _readAuthService(BuildContext context) {
    try {
      return context.read<AuthService>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _selectDeadline() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _deadline,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      helpText: 'Pilih tanggal deadline',
    );
    if (date == null || !mounted) return;

    setState(() {
      _deadline = DateTime(date.year, date.month, date.day, 23, 59);
    });
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    final uid = _readAuthService(context)?.currentUser?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan masuk untuk menyimpan tugas.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final provider = context.read<TaskProvider>();
      if (_isEditing) {
        await provider.updateTask(
          uid: uid,
          task: widget.task!.copyWith(
            title: _titleController.text.trim(),
            subject: _subjectController.text.trim(),
            deadline: _deadline,
            priority: _priority,
            isDone: _isDone,
          ),
        );
      } else {
        await provider.addTask(
          uid: uid,
          title: _titleController.text,
          subject: _subjectController.text,
          deadline: _deadline,
          priority: _priority,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } on FirebaseException catch (error) {
      if (mounted) {
        _showError('Gagal menyimpan tugas', error.message ?? error.code);
      }
    } on StateError catch (error) {
      if (mounted) _showError('Gagal menyimpan tugas', error.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 24),
            SizedBox(
              height: 130,
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 13, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Text(
                        '‹  Kembali',
                        style: TextStyle(
                          color: colors.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 19 / 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tambah / edit tugas',
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 25,
                        fontWeight: FontWeight.w700,
                        height: 31 / 25,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  children: [
                    _buildTextField(
                      label: 'Judul tugas *',
                      controller: _titleController,
                      capitalization: TextCapitalization.sentences,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Judul tugas wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 22),
                    _buildTextField(
                      label: 'Mata kuliah *',
                      controller: _subjectController,
                      capitalization: TextCapitalization.words,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Mata kuliah wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 22),
                    _buildDeadlineField(),
                    const SizedBox(height: 22),
                    _buildPriorityField(),
                    if (_isEditing) ...[
                      const SizedBox(height: 22),
                      _buildDoneCheckbox(),
                    ],
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 82,
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 27),
                child: FilledButton(
                  onPressed: _isSaving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radius),
                    ),
                  ),
                  child: _isSaving
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.onPrimary,
                          ),
                        )
                      : const Text(
                          'Simpan tugas',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required TextCapitalization capitalization,
    required String? Function(String?) validator,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          textCapitalization: capitalization,
          textInputAction: TextInputAction.next,
          style: TextStyle(
            color: colors.onSurface,
            fontSize: 14,
            height: 20 / 14,
          ),
          decoration: _inputDecoration(context),
          validator: validator,
        ),
      ],
    );
  }

  Widget _buildDeadlineField() {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel('Tanggal deadline *'),
        const SizedBox(height: 8),
        InkWell(
          onTap: _selectDeadline,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              border: Border.all(color: colors.outlineVariant),
              borderRadius: BorderRadius.circular(AppTheme.radius),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    formatTaskDate(_deadline),
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 14,
                      height: 20 / 14,
                    ),
                  ),
                ),
                Icon(
                  Icons.calendar_month_outlined,
                  color: colors.secondary,
                  size: 17,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPriorityField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel('Prioritas'),
        const SizedBox(height: 8),
        Row(
          children: [
            _PriorityButton(
              label: 'Rendah',
              selected: _priority == TaskPriority.low,
              onPressed: () => setState(() => _priority = TaskPriority.low),
            ),
            const SizedBox(width: 8),
            _PriorityButton(
              label: 'Sedang',
              selected: _priority == TaskPriority.medium,
              onPressed: () => setState(() => _priority = TaskPriority.medium),
            ),
            const SizedBox(width: 8),
            _PriorityButton(
              label: 'Tinggi',
              selected: _priority == TaskPriority.high,
              onPressed: () => setState(() => _priority = TaskPriority.high),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDoneCheckbox() {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      checked: _isDone,
      label: 'Tandai sebagai selesai',
      child: InkWell(
        onTap: () => setState(() => _isDone = !_isDone),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: _isDone ? colors.primary : colors.surfaceContainerLowest,
                border: Border.all(
                  color: _isDone ? colors.primary : colors.outline,
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(4),
              ),
              child: _isDone
                  ? Icon(Icons.check, color: colors.onPrimary, size: 16)
                  : null,
            ),
            const SizedBox(width: 10),
            Text(
              'Tandai sebagai selesai',
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 19 / 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InputDecoration(
      isDense: true,
      filled: true,
      fillColor: colors.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        borderSide: BorderSide(color: colors.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        borderSide: BorderSide(color: colors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        borderSide: BorderSide(color: colors.error),
      ),
      errorMaxLines: 2,
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Text(
      label,
      style: TextStyle(
        color: colors.onSurface,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 19 / 13,
      ),
    );
  }
}

class _PriorityButton extends StatelessWidget {
  const _PriorityButton({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: SizedBox(
        height: 42,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: selected
                ? colors.primary
                : colors.surfaceContainerLowest,
            foregroundColor: selected
                ? colors.onPrimary
                : colors.onSurfaceVariant,
            side: BorderSide(
              color: selected ? colors.primary : colors.outlineVariant,
            ),
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 19 / 13,
            ),
          ),
        ),
      ),
    );
  }
}
