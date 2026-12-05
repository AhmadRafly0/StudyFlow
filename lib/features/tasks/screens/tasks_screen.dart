import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
  static const _ink = Color(0xFF333333);
  static const _muted = Color(0xFF666666);

  _TaskStatusFilter _statusFilter = _TaskStatusFilter.all;
  String? _priorityFilter;

  void _showError(String action, FirebaseException error) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$action: ${error.message ?? error.code}')),
      );
  }

  Future<void> _toggleTask(String uid, TaskModel task, bool isDone) async {
    try {
      await context.read<TaskProvider>().setTaskDone(
        uid: uid,
        taskId: task.id,
        isDone: isDone,
      );
    } on FirebaseException catch (error) {
      if (mounted) _showError('Gagal mengubah status tugas', error);
    }
  }

  Future<void> _deleteTask(String uid, TaskModel task) async {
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
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    try {
      await context.read<TaskProvider>().deleteTask(uid: uid, taskId: task.id);
    } on FirebaseException catch (error) {
      if (mounted) _showError('Gagal menghapus tugas', error);
    }
  }

  Future<void> _openForm({TaskModel? task}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => TaskFormScreen(task: task)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthService>().currentUser;
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Silakan masuk untuk melihat tugas.')),
      );
    }

    final taskProvider = context.watch<TaskProvider>();
    final tasksStream = taskProvider.tasksFor(user.uid);

    return Scaffold(
      backgroundColor: Colors.white,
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
                            ? const Center(
                                child: CircularProgressIndicator(color: _ink),
                              )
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
      bottomNavigationBar: const _TasksBottomNavigation(),
    );
  }

  Widget _buildHeader(List<TaskModel>? tasks, {required bool hasError}) {
    return SizedBox(
      height: 114,
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'KULIAH / TUGAS',
              style: TextStyle(
                color: Color(0xFF6B6B6B),
                fontSize: 11,
                fontWeight: FontWeight.w600,
                height: 17 / 11,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Tugas kuliah',
              style: TextStyle(
                color: Color(0xFF292929),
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
              style: const TextStyle(
                color: _muted,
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
            PopupMenuButton<String?>(
              initialValue: _priorityFilter,
              onSelected: (priority) =>
                  setState(() => _priorityFilter = priority),
              itemBuilder: (context) => const [
                PopupMenuItem(value: null, child: Text('Semua prioritas')),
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
                  border: Border.all(color: const Color(0xFFBABABA)),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Prioritas: ${_priorityFilter == null ? 'Semua' : taskPriorityLabel(_priorityFilter!)}',
                      style: const TextStyle(
                        color: Color(0xFF4D4D4D),
                        fontSize: 12,
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down, size: 18),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Urutkan: deadline terdekat',
              style: TextStyle(color: _muted, fontSize: 12, height: 18 / 12),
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
        const Text(
          'DAFTAR TUGAS',
          style: TextStyle(
            color: _muted,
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
              style: const TextStyle(color: _muted, fontSize: 14),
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
                  backgroundColor: _ink,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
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
    return SizedBox(
      height: 32,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: selected ? const Color(0xFF333333) : Colors.white,
          foregroundColor: selected ? Colors.white : const Color(0xFF4D4D4D),
          side: BorderSide(
            color: selected ? const Color(0xFF333333) : const Color(0xFFBABABA),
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

  @override
  Widget build(BuildContext context) {
    final done = task.isDone;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: done ? const Color(0xFFF7F7F7) : Colors.white,
        border: Border.all(color: const Color(0xFFC2C2C2)),
        borderRadius: BorderRadius.circular(8),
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
                      color: done ? const Color(0xFF3D3D3D) : Colors.white,
                      border: Border.all(color: const Color(0xFF595959)),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: done
                        ? const Icon(Icons.check, color: Colors.white, size: 16)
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
                    color: done
                        ? const Color(0xFF6B6B6B)
                        : const Color(0xFF292929),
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
            style: const TextStyle(
              color: _TasksScreenState._muted,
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
                  style: const TextStyle(
                    color: Color(0xFF474747),
                    fontSize: 12,
                    height: 18 / 12,
                  ),
                ),
              ),
              Text(
                taskPriorityLabel(task.priority),
                style: const TextStyle(
                  color: Color(0xFF595959),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  height: 17 / 11,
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
                  style: const TextStyle(
                    color: Color(0xFF666666),
                    fontSize: 11,
                    height: 17 / 11,
                  ),
                ),
              ),
              _TextAction(label: 'Edit', onPressed: onEdit),
              const SizedBox(width: 14),
              _TextAction(label: 'Hapus', onPressed: onDelete),
            ],
          ),
        ],
      ),
    );
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF292929),
            fontSize: 11,
            fontWeight: FontWeight.w500,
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

class _TasksBottomNavigation extends StatelessWidget {
  const _TasksBottomNavigation();

  @override
  Widget build(BuildContext context) {
    const items = [
      (label: 'Beranda', icon: Icons.home_outlined),
      (label: 'Tugas', icon: Icons.assignment_outlined),
      (label: 'Jadwal', icon: Icons.calendar_month_outlined),
      (label: 'Timer', icon: Icons.timer_outlined),
      (label: 'Lainnya', icon: Icons.more_horiz),
    ];

    return SafeArea(
      top: false,
      child: Container(
        height: 88,
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFCCCCCC))),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            for (final item in items)
              Expanded(
                child: Container(
                  decoration: item.label == 'Tugas'
                      ? BoxDecoration(
                          color: const Color(0xFFE6E6E6),
                          borderRadius: BorderRadius.circular(12),
                        )
                      : null,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(item.icon, size: 22, color: Colors.black87),
                      const SizedBox(height: 6),
                      Text(item.label, style: const TextStyle(fontSize: 12)),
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
