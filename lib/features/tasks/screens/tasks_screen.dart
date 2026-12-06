import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/task_model.dart';
import '../../../services/auth_service.dart';
import '../providers/task_provider.dart';
import '../task_formatters.dart';
import 'task_form_screen.dart';

enum _TaskStatusFilter { all, pending, done }

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  static const _allPrioritiesValue = '';

  _TaskStatusFilter _statusFilter = _TaskStatusFilter.all;
  String? _priorityFilter;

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

  static TaskProvider? _watchTaskProvider(BuildContext context) {
    try {
      return context.watch<TaskProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _toggleTask(String uid, TaskModel task, bool isDone) async {
    try {
      await context.read<TaskProvider>().setTaskDone(
        uid: uid,
        taskId: task.id,
        isDone: isDone,
      );
    } on FirebaseException catch (error) {
      if (mounted) {
        _showError('Gagal mengubah status tugas', error.message ?? error.code);
      }
    } on StateError catch (error) {
      if (mounted) _showError('Gagal mengubah status tugas', error.message);
    }
  }

  Future<void> _deleteTask(String uid, TaskModel task) async {
    final colors = Theme.of(context).colorScheme;
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus tugas?'),
        content: Text('Tugas "${task.title}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    try {
      await context.read<TaskProvider>().deleteTask(uid: uid, taskId: task.id);
    } on FirebaseException catch (error) {
      if (mounted) {
        _showError('Gagal menghapus tugas', error.message ?? error.code);
      }
    } on StateError catch (error) {
      if (mounted) _showError('Gagal menghapus tugas', error.message);
    }
  }

  Future<void> _openForm({TaskModel? task}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => TaskFormScreen(task: task)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _readAuthService(context)?.currentUser;
    final taskProvider = _watchTaskProvider(context);
    if (user == null || taskProvider == null) {
      return const Scaffold(
        body: Center(child: Text('Silakan masuk untuk melihat tugas.')),
      );
    }

    final tasksStream = taskProvider.tasksFor(user.uid);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SizedBox(height: 24),
            Expanded(
              child: StreamBuilder<List<TaskModel>>(
                stream: tasksStream,
                builder: (context, snapshot) {
                  final tasks = snapshot.data ?? const <TaskModel>[];
                  final pendingCount = tasks
                      .where((task) => !task.isDone)
                      .length;
                  final doneCount = tasks.length - pendingCount;

                  return Column(
                    children: [
                      _buildHeader(
                        snapshot.hasData ? tasks : null,
                        hasError: snapshot.hasError,
                      ),
                      _buildFilters(
                        allCount: tasks.length,
                        pendingCount: pendingCount,
                        doneCount: doneCount,
                      ),
                      Expanded(
                        child: snapshot.hasError
                            ? _StreamError(
                                error: snapshot.error!,
                                onRetry: taskProvider.refresh,
                              )
                            : !snapshot.hasData
                            ? const Center(child: CircularProgressIndicator())
                            : _buildTaskList(
                                tasks: tasks,
                                uid: user.uid,
                                allCount: tasks.length,
                              ),
                      ),
                      _buildAddButton(),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(List<TaskModel>? tasks, {required bool hasError}) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 114,
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'KULIAH / TUGAS',
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                height: 17 / 11,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Tugas kuliah',
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 28,
                fontWeight: FontWeight.w700,
                height: 34 / 28,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              tasks == null
                  ? (hasError ? 'Tugas tidak tersedia' : 'Memuat tugas...')
                  : '${tasks.where((task) => !task.isDone).length} belum selesai  ·  '
                        '${tasks.where((task) => task.isDone).length} selesai',
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 14,
                height: 20 / 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters({
    required int allCount,
    required int pendingCount,
    required int doneCount,
  }) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 109,
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _StatusChip(
                  label: 'Semua',
                  count: allCount,
                  selected: _statusFilter == _TaskStatusFilter.all,
                  onPressed: () =>
                      setState(() => _statusFilter = _TaskStatusFilter.all),
                ),
                const SizedBox(width: 6),
                _StatusChip(
                  label: 'Belum',
                  count: pendingCount,
                  selected: _statusFilter == _TaskStatusFilter.pending,
                  onPressed: () =>
                      setState(() => _statusFilter = _TaskStatusFilter.pending),
                ),
                const SizedBox(width: 6),
                _StatusChip(
                  label: 'Selesai',
                  count: doneCount,
                  selected: _statusFilter == _TaskStatusFilter.done,
                  onPressed: () =>
                      setState(() => _statusFilter = _TaskStatusFilter.done),
                ),
              ],
            ),
            const SizedBox(height: 8),
            PopupMenuButton<String>(
              initialValue: _priorityFilter ?? _allPrioritiesValue,
              onSelected: (priority) => setState(
                () => _priorityFilter = priority == _allPrioritiesValue
                    ? null
                    : priority,
              ),
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: _allPrioritiesValue,
                  child: Text('Semua prioritas'),
                ),
                PopupMenuItem(value: TaskPriority.low, child: Text('Rendah')),
                PopupMenuItem(
                  value: TaskPriority.medium,
                  child: Text('Sedang'),
                ),
                PopupMenuItem(value: TaskPriority.high, child: Text('Tinggi')),
              ],
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  border: Border.all(color: colors.outline),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Prioritas: ${_priorityFilter == null ? 'Semua' : taskPriorityLabel(_priorityFilter!)}',
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 12,
                      ),
                    ),
                    Icon(
                      Icons.arrow_drop_down,
                      size: 18,
                      color: colors.secondary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Urutkan: deadline terdekat',
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 12,
                height: 18 / 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskList({
    required List<TaskModel> tasks,
    required String uid,
    required int allCount,
  }) {
    final colors = Theme.of(context).colorScheme;
    final visibleTasks = tasks.where((task) {
      final statusMatches = switch (_statusFilter) {
        _TaskStatusFilter.all => true,
        _TaskStatusFilter.pending => !task.isDone,
        _TaskStatusFilter.done => task.isDone,
      };
      return statusMatches &&
          (_priorityFilter == null || task.priority == _priorityFilter);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
      children: [
        Text(
          'DAFTAR TUGAS',
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            height: 17 / 11,
          ),
        ),
        const SizedBox(height: 10),
        if (visibleTasks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Text(
              allCount == 0
                  ? 'Belum ada tugas. Tambahkan tugas pertamamu.'
                  : 'Tidak ada tugas yang cocok dengan filter.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 14),
            ),
          )
        else
          for (var index = 0; index < visibleTasks.length; index++) ...[
            if (index > 0) const SizedBox(height: 10),
            _TaskCard(
              task: visibleTasks[index],
              onToggle: (value) => _toggleTask(uid, visibleTasks[index], value),
              onEdit: () => _openForm(task: visibleTasks[index]),
              onDelete: () => _deleteTask(uid, visibleTasks[index]),
            ),
          ],
      ],
    );
  }

  Widget _buildAddButton() {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 77,
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 342),
            child: SizedBox(
              width: double.infinity,
              height: 47,
              child: FilledButton(
                onPressed: _openForm,
                style: FilledButton.styleFrom(
                  backgroundColor: colors.primary,
                  foregroundColor: colors.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                  ),
                  padding: EdgeInsets.zero,
                ),
                child: const Text(
                  '+  Tambah tugas',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 32,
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
          padding: const EdgeInsets.symmetric(horizontal: 12),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        child: Text(
          '$label · $count',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final TaskModel task;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  (Color, Color) _priorityColors(AppCategoryColors categories) {
    return switch (task.priority) {
      TaskPriority.high => (
        categories.tasksContainer,
        categories.tasksOnContainer,
      ),
      TaskPriority.low => (
        categories.focusContainer,
        categories.focusOnContainer,
      ),
      _ => (
        categories.notesContainer,
        categories.notesOnContainer,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final categories = AppCategoryColors.of(context);
    final done = task.isDone;
    final isOverdue = !done && task.deadline.isBefore(DateTime.now());
    final (priorityBg, priorityFg) = _priorityColors(categories);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: done
            ? colors.surfaceContainerLow
            : colors.surfaceContainerLowest,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Semantics(
                checked: done,
                button: true,
                label: done ? 'Tandai belum selesai' : 'Tandai selesai',
                child: InkWell(
                  onTap: () => onToggle(!done),
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: done
                          ? colors.primary
                          : colors.surfaceContainerLowest,
                      border: Border.all(
                        color: done ? colors.primary : colors.outline,
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: done
                        ? Icon(Icons.check, color: colors.onPrimary, size: 16)
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: done ? colors.onSurfaceVariant : colors.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 21 / 15,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            task.subject,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 12,
              height: 18 / 12,
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: Text(
                  formatTaskDeadline(task.deadline),
                  style: TextStyle(
                    color: isOverdue ? colors.error : colors.onSurfaceVariant,
                    fontSize: 12,
                    height: 18 / 12,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: priorityBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  taskPriorityLabel(task.priority),
                  style: TextStyle(
                    color: priorityFg,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    height: 17 / 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: Text(
                  done ? 'Selesai' : 'Belum selesai',
                  style: TextStyle(
                    color: done
                        ? categories.focusOnContainer
                        : colors.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: done ? FontWeight.w600 : FontWeight.w400,
                    height: 17 / 11,
                  ),
                ),
              ),
              _TextAction(
                label: 'Edit',
                color: colors.primary,
                onPressed: onEdit,
              ),
              const SizedBox(width: 14),
              _TextAction(
                label: 'Hapus',
                color: colors.error,
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _StreamError extends StatelessWidget {
  const _StreamError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Gagal memuat tugas: $error', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}
