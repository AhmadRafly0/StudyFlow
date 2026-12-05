import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:studyflow/core/constants/app_constants.dart';
import 'package:studyflow/features/home/main_navigation.dart';
import 'package:studyflow/features/home/screens/home_screen.dart';
import 'package:studyflow/features/tasks/providers/task_provider.dart';
import 'package:studyflow/features/tasks/screens/task_form_screen.dart';
import 'package:studyflow/features/tasks/screens/tasks_screen.dart';
import 'package:studyflow/features/timer/providers/session_provider.dart';
import 'package:studyflow/models/session_model.dart';
import 'package:studyflow/models/task_model.dart';
import 'package:studyflow/services/auth_service.dart';

class _FakeUser implements User {
  _FakeUser({required this.uid, this.displayName});

  @override
  final String uid;

  @override
  final String? displayName;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService implements AuthService {
  _FakeAuthService({User? initialUser}) : _currentUser = initialUser;

  final StreamController<User?> _authStateController =
      StreamController<User?>.broadcast();
  final User? _currentUser;

  @override
  User? get currentUser => _currentUser;

  @override
  Stream<User?> get authStateChanges => _authStateController.stream;

  Future<void> dispose() => _authStateController.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSessionProvider extends ChangeNotifier implements SessionProvider {
  @override
  List<SessionModel> get sessions => const <SessionModel>[];

  @override
  void startListening() {}

  @override
  Future<String?> recordCompletedFocus({
    required DateTime startedAt,
    required DateTime completedAt,
    required int durationMinutes,
    int? durationSeconds,
    String taskId = '',
    String title = AppConstants.defaultSessionTitle,
  }) async => null;

  @override
  Future<void> renameSession(String sessionId, String title) async {}

  @override
  Future<void> deleteSession(String sessionId) async {}

  @override
  void clear() {
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AddTaskCall {
  const _AddTaskCall({
    required this.uid,
    required this.title,
    required this.subject,
    required this.deadline,
    required this.priority,
  });

  final String uid;
  final String title;
  final String subject;
  final DateTime deadline;
  final String priority;
}

class _FakeTaskProvider extends ChangeNotifier implements TaskProvider {
  _FakeTaskProvider({List<TaskModel>? initialTasks})
    : _items = List<TaskModel>.from(initialTasks ?? const <TaskModel>[]);

  final List<TaskModel> _items;
  final List<StreamController<List<TaskModel>>> _controllers =
      <StreamController<List<TaskModel>>>[];

  String? _cachedUid;
  Stream<List<TaskModel>>? _cachedStream;
  int _nextId = 100;

  final List<_AddTaskCall> addCalls = <_AddTaskCall>[];
  final List<({String uid, TaskModel task})> updateCalls =
      <({String uid, TaskModel task})>[];
  final List<({String uid, String taskId, bool isDone})> toggleCalls =
      <({String uid, String taskId, bool isDone})>[];
  final List<({String uid, String taskId})> deleteCalls =
      <({String uid, String taskId})>[];

  Object? nextMutationError;

  List<TaskModel> _sortedItems() {
    final sorted = List<TaskModel>.from(_items)
      ..sort((a, b) => a.deadline.compareTo(b.deadline));
    return List<TaskModel>.unmodifiable(sorted);
  }

  void _emit() {
    final snapshot = _sortedItems();
    for (final controller in _controllers) {
      if (!controller.isClosed) {
        controller.add(snapshot);
      }
    }
  }

  void _throwIfConfigured() {
    final error = nextMutationError;
    if (error != null) {
      nextMutationError = null;
      throw error;
    }
  }

  @override
  Stream<List<TaskModel>> tasksFor(String uid) {
    if (uid.isEmpty) {
      throw ArgumentError.value(uid, 'uid', 'UID tidak boleh kosong');
    }
    if (_cachedUid == uid && _cachedStream != null) {
      return _cachedStream!;
    }
    _cachedUid = uid;
    late final StreamController<List<TaskModel>> controller;
    controller = StreamController<List<TaskModel>>.broadcast(
      onListen: () {
        scheduleMicrotask(() {
          if (!controller.isClosed) {
            controller.add(_sortedItems());
          }
        });
      },
    );
    _controllers.add(controller);
    _cachedStream = controller.stream;
    return _cachedStream!;
  }

  @override
  Future<void> addTask({
    required String uid,
    required String title,
    required String subject,
    required DateTime deadline,
    required String priority,
  }) async {
    _throwIfConfigured();
    addCalls.add(
      _AddTaskCall(
        uid: uid,
        title: title,
        subject: subject,
        deadline: deadline,
        priority: priority,
      ),
    );
    _items.add(
      TaskModel(
        id: 't-${_nextId++}',
        title: title.trim(),
        subject: subject.trim(),
        deadline: deadline,
        priority: priority,
        isDone: false,
        createdAt: DateTime(2026, 5, 1),
      ),
    );
    _emit();
  }

  @override
  Future<void> updateTask({
    required String uid,
    required TaskModel task,
  }) async {
    _throwIfConfigured();
    updateCalls.add((uid: uid, task: task));
    final index = _items.indexWhere((item) => item.id == task.id);
    if (index != -1) {
      _items[index] = task;
    }
    _emit();
  }

  @override
  Future<void> setTaskDone({
    required String uid,
    required String taskId,
    required bool isDone,
  }) async {
    _throwIfConfigured();
    toggleCalls.add((uid: uid, taskId: taskId, isDone: isDone));
    final index = _items.indexWhere((item) => item.id == taskId);
    if (index != -1) {
      _items[index] = _items[index].copyWith(isDone: isDone);
    }
    _emit();
  }

  @override
  Future<void> deleteTask({required String uid, required String taskId}) async {
    _throwIfConfigured();
    deleteCalls.add((uid: uid, taskId: taskId));
    _items.removeWhere((item) => item.id == taskId);
    _emit();
  }

  @override
  void refresh() {
    _cachedUid = null;
    _cachedStream = null;
    notifyListeners();
  }

  @override
  void clear() {
    _cachedUid = null;
    _cachedStream = null;
    _items.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.close();
    }
    super.dispose();
  }
}

List<TaskModel> _sampleTasks() {
  return <TaskModel>[
    TaskModel(
      id: 't1',
      title: 'Laporan PKB',
      subject: 'Kecerdasan Buatan',
      deadline: DateTime(2027, 6, 10, 23, 59),
      priority: TaskPriority.high,
      isDone: false,
      createdAt: DateTime(2026, 5, 1),
    ),
    TaskModel(
      id: 't2',
      title: 'Latihan SQL',
      subject: 'Basis Data',
      deadline: DateTime(2027, 6, 12, 10, 0),
      priority: TaskPriority.medium,
      isDone: false,
      createdAt: DateTime(2026, 5, 2),
    ),
    TaskModel(
      id: 't3',
      title: 'Resume Bab 2',
      subject: 'Pemrograman Web',
      deadline: DateTime(2027, 6, 14, 18, 0),
      priority: TaskPriority.high,
      isDone: true,
      createdAt: DateTime(2026, 5, 3),
    ),
  ];
}

Future<void> _pumpMainNavigation(
  WidgetTester tester, {
  required _FakeAuthService auth,
  required _FakeTaskProvider taskProvider,
  required _FakeSessionProvider sessionProvider,
}) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<AuthService>.value(value: auth),
        ChangeNotifierProvider<TaskProvider>.value(value: taskProvider),
        ChangeNotifierProvider<SessionProvider>.value(value: sessionProvider),
      ],
      child: const MaterialApp(home: MainNavigation()),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets(
    'MainNavigation menampilkan TasksScreen di tab Tugas tanpa navbar ganda',
    (tester) async {
      final auth = _FakeAuthService(
        initialUser: _FakeUser(uid: 'uid-1', displayName: 'Budi'),
      );
      final taskProvider = _FakeTaskProvider(initialTasks: _sampleTasks());
      final sessionProvider = _FakeSessionProvider();
      addTearDown(() async {
        taskProvider.dispose();
        sessionProvider.dispose();
        await auth.dispose();
      });

      await _pumpMainNavigation(
        tester,
        auth: auth,
        taskProvider: taskProvider,
        sessionProvider: sessionProvider,
      );

      // Awalnya di tab Beranda, TasksScreen belum terlihat.
      expect(find.text('Tugas kuliah').hitTestable(), findsNothing);

      // Pastikan hanya ada satu NavigationBar dan satu label setiap tab.
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Tugas'), findsOneWidget);

      await tester.tap(find.text('Tugas'));
      await tester.pump();

      expect(find.text('Layar Tugas sedang dikerjakan'), findsNothing);
      expect(find.text('Tugas kuliah').hitTestable(), findsOneWidget);
      expect(find.text('Laporan PKB').hitTestable(), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Tugas'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Tombol Lihat Semua pada Tugas Terdekat di Beranda berpindah ke tab Tugas',
    (tester) async {
      final auth = _FakeAuthService(
        initialUser: _FakeUser(uid: 'uid-1', displayName: 'Budi'),
      );
      final taskProvider = _FakeTaskProvider(initialTasks: _sampleTasks());
      final sessionProvider = _FakeSessionProvider();
      addTearDown(() async {
        taskProvider.dispose();
        sessionProvider.dispose();
        await auth.dispose();
      });

      await _pumpMainNavigation(
        tester,
        auth: auth,
        taskProvider: taskProvider,
        sessionProvider: sessionProvider,
      );

      final homeListView = find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byType(ListView),
      );
      final seeAllTasksButton = find.text('Lihat Semua >').last;
      await tester.dragUntilVisible(
        seeAllTasksButton,
        homeListView,
        const Offset(0, -200),
      );
      await tester.pump();

      await tester.tap(seeAllTasksButton);
      await tester.pump();

      expect(find.text('Tugas kuliah').hitTestable(), findsOneWidget);
      final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 1);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Filter di tab Tugas tetap terjaga saat berpindah tab dan kembali', (
    tester,
  ) async {
    final auth = _FakeAuthService(
      initialUser: _FakeUser(uid: 'uid-1', displayName: 'Budi'),
    );
    final taskProvider = _FakeTaskProvider(initialTasks: _sampleTasks());
    final sessionProvider = _FakeSessionProvider();
    addTearDown(() async {
      taskProvider.dispose();
      sessionProvider.dispose();
      await auth.dispose();
    });

    await _pumpMainNavigation(
      tester,
      auth: auth,
      taskProvider: taskProvider,
      sessionProvider: sessionProvider,
    );

    await tester.tap(find.text('Tugas'));
    await tester.pump();

    // Ubah filter status ke "Selesai" dan prioritas ke "Tinggi".
    await tester.tap(find.text('Selesai · 1'));
    await tester.pump();

    await tester.tap(find.text('Prioritas: Semua'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tinggi').last);
    await tester.pumpAndSettle();

    expect(find.text('Resume Bab 2').hitTestable(), findsOneWidget);
    expect(find.text('Laporan PKB').hitTestable(), findsNothing);

    // Pindah ke tab Lainnya lalu kembali ke tab Tugas.
    await tester.tap(find.text('Lainnya'));
    await tester.pump();
    expect(find.text('Catatan Belajar').hitTestable(), findsOneWidget);
    expect(find.text('Tugas kuliah').hitTestable(), findsNothing);

    await tester.tap(find.text('Tugas'));
    await tester.pump();

    expect(find.text('Tugas kuliah').hitTestable(), findsOneWidget);
    expect(find.text('Prioritas: Tinggi').hitTestable(), findsOneWidget);
    expect(find.text('Resume Bab 2').hitTestable(), findsOneWidget);
    expect(find.text('Laporan PKB').hitTestable(), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Alur tambah tugas memvalidasi input dan memanggil addTask', (
    tester,
  ) async {
    final auth = _FakeAuthService(
      initialUser: _FakeUser(uid: 'uid-1', displayName: 'Budi'),
    );
    final taskProvider = _FakeTaskProvider(initialTasks: _sampleTasks());
    final sessionProvider = _FakeSessionProvider();
    addTearDown(() async {
      taskProvider.dispose();
      sessionProvider.dispose();
      await auth.dispose();
    });

    await _pumpMainNavigation(
      tester,
      auth: auth,
      taskProvider: taskProvider,
      sessionProvider: sessionProvider,
    );

    await tester.tap(find.text('Tugas'));
    await tester.pump();

    await tester.tap(find.text('+  Tambah tugas'));
    await tester.pumpAndSettle();

    expect(find.byType(TaskFormScreen), findsOneWidget);
    expect(find.text('Tambah / edit tugas'), findsOneWidget);
    expect(find.text('Tandai sebagai selesai'), findsNothing);

    // Uji validasi ketika form kosong.
    await tester.tap(find.text('Simpan tugas'));
    await tester.pump();
    expect(find.text('Judul tugas wajib diisi.'), findsOneWidget);
    expect(find.text('Mata kuliah wajib diisi.'), findsOneWidget);
    expect(taskProvider.addCalls, isEmpty);

    // Isi field dan pilih prioritas Tinggi.
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Makalah Etika AI');
    await tester.enterText(fields.at(1), 'Etika Profesi');
    await tester.drag(
      find.descendant(
        of: find.byType(TaskFormScreen),
        matching: find.byType(ListView),
      ),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tinggi'));
    await tester.pump();

    await tester.tap(find.text('Simpan tugas'));
    await tester.pumpAndSettle();

    expect(find.byType(TaskFormScreen), findsNothing);
    expect(taskProvider.addCalls, hasLength(1));
    expect(taskProvider.addCalls.single.uid, 'uid-1');
    expect(taskProvider.addCalls.single.title, 'Makalah Etika AI');
    expect(taskProvider.addCalls.single.subject, 'Etika Profesi');
    expect(taskProvider.addCalls.single.priority, TaskPriority.high);

    expect(find.text('Makalah Etika AI').hitTestable(), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Alur edit tugas memperbarui tugas melalui TaskFormScreen', (
    tester,
  ) async {
    final auth = _FakeAuthService(
      initialUser: _FakeUser(uid: 'uid-1', displayName: 'Budi'),
    );
    final taskProvider = _FakeTaskProvider(initialTasks: _sampleTasks());
    final sessionProvider = _FakeSessionProvider();
    addTearDown(() async {
      taskProvider.dispose();
      sessionProvider.dispose();
      await auth.dispose();
    });

    await _pumpMainNavigation(
      tester,
      auth: auth,
      taskProvider: taskProvider,
      sessionProvider: sessionProvider,
    );

    await tester.tap(find.text('Tugas'));
    await tester.pump();

    await tester.tap(find.text('Edit').first);
    await tester.pumpAndSettle();

    expect(find.byType(TaskFormScreen), findsOneWidget);
    expect(find.text('Laporan PKB'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Laporan PKB Revisi');
    await tester.drag(
      find.descendant(
        of: find.byType(TaskFormScreen),
        matching: find.byType(ListView),
      ),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tandai sebagai selesai'), findsOneWidget);
    await tester.ensureVisible(find.text('Rendah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rendah'));
    await tester.ensureVisible(find.text('Tandai sebagai selesai'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tandai sebagai selesai'));
    await tester.pump();

    await tester.tap(find.text('Simpan tugas'));
    await tester.pumpAndSettle();

    expect(find.byType(TaskFormScreen), findsNothing);
    expect(taskProvider.updateCalls, hasLength(1));
    final updated = taskProvider.updateCalls.single.task;
    expect(taskProvider.updateCalls.single.uid, 'uid-1');
    expect(updated.id, 't1');
    expect(updated.title, 'Laporan PKB Revisi');
    expect(updated.priority, TaskPriority.low);
    expect(updated.isDone, isTrue);

    expect(find.text('Laporan PKB Revisi').hitTestable(), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Alur hapus tugas menampilkan dialog konfirmasi untuk Batal dan Hapus',
    (tester) async {
      final auth = _FakeAuthService(
        initialUser: _FakeUser(uid: 'uid-1', displayName: 'Budi'),
      );
      final taskProvider = _FakeTaskProvider(initialTasks: _sampleTasks());
      final sessionProvider = _FakeSessionProvider();
      addTearDown(() async {
        taskProvider.dispose();
        sessionProvider.dispose();
        await auth.dispose();
      });

      await _pumpMainNavigation(
        tester,
        auth: auth,
        taskProvider: taskProvider,
        sessionProvider: sessionProvider,
      );

      await tester.tap(find.text('Tugas'));
      await tester.pump();

      // Tekan Hapus pada tugas pertama lalu pilih Batal.
      await tester.tap(find.text('Hapus').first);
      await tester.pumpAndSettle();

      expect(find.text('Hapus tugas?'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      expect(taskProvider.deleteCalls, isEmpty);
      expect(find.text('Laporan PKB').hitTestable(), findsOneWidget);

      // Tekan Hapus lagi lalu konfirmasi Hapus di dalam AlertDialog.
      await tester.tap(find.text('Hapus').first);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Hapus'),
        ),
      );
      await tester.pumpAndSettle();

      expect(taskProvider.deleteCalls, hasLength(1));
      expect(taskProvider.deleteCalls.single, (uid: 'uid-1', taskId: 't1'));
      expect(find.text('Laporan PKB'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Toggle checkbox dan kombinasi filter status/prioritas bekerja', (
    tester,
  ) async {
    final auth = _FakeAuthService(
      initialUser: _FakeUser(uid: 'uid-1', displayName: 'Budi'),
    );
    final taskProvider = _FakeTaskProvider(initialTasks: _sampleTasks());
    final sessionProvider = _FakeSessionProvider();
    addTearDown(() async {
      taskProvider.dispose();
      sessionProvider.dispose();
      await auth.dispose();
    });

    await _pumpMainNavigation(
      tester,
      auth: auth,
      taskProvider: taskProvider,
      sessionProvider: sessionProvider,
    );

    await tester.tap(find.text('Tugas'));
    await tester.pump();

    // Centang tugas belum selesai pertama (t1: Laporan PKB).
    await tester.tap(find.bySemanticsLabel('Tandai selesai').first);
    await tester.pump();
    await tester.pump();

    expect(taskProvider.toggleCalls, hasLength(1));
    expect(taskProvider.toggleCalls.single, (
      uid: 'uid-1',
      taskId: 't1',
      isDone: true,
    ));
    expect(find.text('Semua · 3').hitTestable(), findsOneWidget);
    expect(find.text('Belum · 1').hitTestable(), findsOneWidget);
    expect(find.text('Selesai · 2').hitTestable(), findsOneWidget);

    // Filter status "Belum" -> hanya Latihan SQL (Sedang).
    await tester.tap(find.text('Belum · 1'));
    await tester.pump();
    expect(find.text('Latihan SQL').hitTestable(), findsOneWidget);
    expect(find.text('Laporan PKB').hitTestable(), findsNothing);

    // Tambah filter prioritas "Rendah" -> tidak ada hasil cocok.
    await tester.tap(find.text('Prioritas: Semua'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rendah').last);
    await tester.pumpAndSettle();
    expect(
      find.text('Tidak ada tugas yang cocok dengan filter.').hitTestable(),
      findsOneWidget,
    );

    // Kembalikan ke Semua status + Semua prioritas.
    await tester.tap(find.text('Semua · 3'));
    await tester.pump();
    await tester.tap(find.text('Prioritas: Rendah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Semua prioritas').last);
    await tester.pumpAndSettle();

    expect(find.text('Laporan PKB').hitTestable(), findsOneWidget);

    final tasksListView = find.descendant(
      of: find.byType(TasksScreen),
      matching: find.byType(ListView),
    );
    await tester.dragUntilVisible(
      find.text('Latihan SQL'),
      tasksListView,
      const Offset(0, -120),
    );
    await tester.pumpAndSettle();
    expect(find.text('Latihan SQL').hitTestable(), findsOneWidget);

    await tester.dragUntilVisible(
      find.text('Resume Bab 2'),
      tasksListView,
      const Offset(0, -120),
    );
    await tester.pumpAndSettle();
    expect(find.text('Resume Bab 2').hitTestable(), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'TasksScreen menangani ketiadaan provider dan error aksi CRUD dengan aman',
    (tester) async {
      // Tanpa AuthService / TaskProvider tetap aman dirender.
      await tester.pumpWidget(const MaterialApp(home: TasksScreen()));
      await tester.pump();
      expect(find.text('Silakan masuk untuk melihat tugas.'), findsOneWidget);

      // Dengan provider lengkap, error StateError/FirebaseException memunculkan SnackBar.
      final auth = _FakeAuthService(
        initialUser: _FakeUser(uid: 'uid-1', displayName: 'Budi'),
      );
      final taskProvider = _FakeTaskProvider(initialTasks: _sampleTasks());
      addTearDown(() async {
        taskProvider.dispose();
        await auth.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<AuthService>.value(value: auth),
            ChangeNotifierProvider<TaskProvider>.value(value: taskProvider),
          ],
          child: const MaterialApp(home: TasksScreen()),
        ),
      );
      await tester.pump();
      await tester.pump();

      taskProvider.nextMutationError = StateError('Sesi pengguna tidak valid.');
      await tester.tap(find.bySemanticsLabel('Tandai selesai').first);
      await tester.pump();
      expect(
        find.text('Gagal mengubah status tugas: Sesi pengguna tidak valid.'),
        findsOneWidget,
      );

      taskProvider.nextMutationError = FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Akses ditolak',
      );
      await tester.tap(find.text('Hapus').first);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Hapus'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Gagal menghapus tugas: Akses ditolak'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox());
    },
  );
}
