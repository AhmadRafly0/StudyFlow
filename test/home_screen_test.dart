import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:studyflow/core/constants/app_constants.dart';
import 'package:studyflow/features/home/main_navigation.dart';
import 'package:studyflow/features/home/screens/home_screen.dart';
import 'package:studyflow/features/schedule/providers/schedule_provider.dart';
import 'package:studyflow/features/tasks/providers/task_provider.dart';
import 'package:studyflow/features/tasks/screens/task_form_screen.dart';
import 'package:studyflow/features/timer/providers/session_provider.dart';
import 'package:studyflow/features/timer/widgets/task_dropdown.dart';
import 'package:studyflow/models/schedule_model.dart';
import 'package:studyflow/models/session_model.dart';
import 'package:studyflow/models/task_model.dart';
import 'package:studyflow/services/auth_service.dart';
import 'package:studyflow/services/quote_service.dart';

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

class _FakeUser implements User {
  _FakeUser({required this.uid, this.displayName, this.email});

  @override
  final String uid;

  @override
  final String? displayName;

  @override
  final String? email;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService implements AuthService {
  _FakeAuthService({this.currentUser});

  @override
  final User? currentUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeQuoteService implements QuoteService {
  final Quote quote = const Quote(
    text: 'Terus belajar setiap hari.',
    author: 'Tim',
  );
  int fetchCalls = 0;

  @override
  Future<Quote> fetchRandomQuote() async {
    fetchCalls++;
    return quote;
  }

  @override
  Quote getFallbackQuote() => quote;
}

class _FakeScheduleProvider extends ChangeNotifier implements ScheduleProvider {
  _FakeScheduleProvider({
    List<ScheduleModel>? initialSchedules,
    this._isLoading = false,
    this.clearErrorOnForceRetry = false,
  }) : _items = List<ScheduleModel>.from(
         initialSchedules ?? const <ScheduleModel>[],
       );

  final List<ScheduleModel> _items;
  bool _isLoading;
  String? _errorMessage;
  bool clearErrorOnForceRetry;

  int startListeningCalls = 0;
  final List<bool> startListeningForceArgs = <bool>[];

  @override
  List<ScheduleModel> get schedules => List<ScheduleModel>.unmodifiable(_items);

  @override
  bool get isLoading => _isLoading;

  @override
  String? get errorMessage => _errorMessage;

  void setSchedules(List<ScheduleModel> items) {
    _items
      ..clear()
      ..addAll(items);
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  void setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void setError(String? message) {
    _errorMessage = message;
    _isLoading = false;
    notifyListeners();
  }

  @override
  Future<void> startListening({bool force = false}) async {
    startListeningCalls++;
    startListeningForceArgs.add(force);
    if (force && clearErrorOnForceRetry) {
      _errorMessage = null;
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  List<ScheduleModel> getSchedulesByDay(int day) {
    // Sengaja tidak diurutkan di fake untuk memastikan HomeScreen ikut mengurutkan.
    return _items.where((item) => item.day == day).toList();
  }

  @override
  Future<void> addSchedule(ScheduleModel schedule) async {}

  @override
  Future<void> updateSchedule(ScheduleModel schedule) async {}

  @override
  Future<void> deleteSchedule(String scheduleId) async {}

  @override
  void clear() {
    _items.clear();
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}

class _FakeTaskProvider extends ChangeNotifier implements TaskProvider {
  _FakeTaskProvider({
    List<TaskModel>? initialTasks,
    this.deferInitialEmit = false,
  }) : _items = List<TaskModel>.from(initialTasks ?? const <TaskModel>[]);

  final List<TaskModel> _items;
  final bool deferInitialEmit;
  final List<StreamController<List<TaskModel>>> _controllers =
      <StreamController<List<TaskModel>>>[];

  String? _cachedUid;
  Stream<List<TaskModel>>? _cachedStream;
  int refreshCalls = 0;
  final List<({String uid, String taskId, bool isDone})> toggleCalls =
      <({String uid, String taskId, bool isDone})>[];
  Object? nextToggleError;
  Completer<void>? toggleGate;

  List<TaskModel> _sortedItems() {
    final sorted = List<TaskModel>.from(_items)
      ..sort((a, b) => a.deadline.compareTo(b.deadline));
    return List<TaskModel>.unmodifiable(sorted);
  }

  void emitTasks(List<TaskModel> tasks) {
    final next = List<TaskModel>.from(tasks);
    _items
      ..clear()
      ..addAll(next);
    final snapshot = _sortedItems();
    for (final controller in _controllers) {
      if (!controller.isClosed) {
        controller.add(snapshot);
      }
    }
  }

  void emitError(Object error) {
    for (final controller in _controllers) {
      if (!controller.isClosed) {
        controller.addError(error);
      }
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
        if (deferInitialEmit) return;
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
  }) async {}

  @override
  Future<void> updateTask({
    required String uid,
    required TaskModel task,
  }) async {}

  @override
  Future<void> setTaskDone({
    required String uid,
    required String taskId,
    required bool isDone,
  }) async {
    final gate = toggleGate;
    if (gate != null) {
      await gate.future;
    }
    final error = nextToggleError;
    if (error != null) {
      nextToggleError = null;
      throw error;
    }
    toggleCalls.add((uid: uid, taskId: taskId, isDone: isDone));
    final index = _items.indexWhere((item) => item.id == taskId);
    if (index != -1) {
      _items[index] = _items[index].copyWith(isDone: isDone);
    }
    emitTasks(_items);
  }

  @override
  Future<void> deleteTask({required String uid, required String taskId}) async {}

  @override
  void refresh() {
    refreshCalls++;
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

final DateTime _fixedNow = DateTime(2026, 12, 7, 10, 0); // Senin (weekday = 1)

TaskModel _task({
  required String id,
  required String title,
  String subject = 'PKB',
  required DateTime deadline,
  bool isDone = false,
}) {
  return TaskModel(
    id: id,
    title: title,
    subject: subject,
    deadline: deadline,
    isDone: isDone,
    createdAt: DateTime(2026, 12, 1),
  );
}

Future<void> _pumpHome(
  WidgetTester tester, {
  AuthService? auth,
  ScheduleProvider? scheduleProvider,
  TaskProvider? taskProvider,
  DateTime Function()? nowProvider,
  QuoteService? quoteService,
  VoidCallback? onSeeAllSchedule,
  VoidCallback? onSeeAllTasks,
}) async {
  final home = HomeScreen(
    nowProvider: nowProvider ?? () => _fixedNow,
    quoteService: quoteService ?? _FakeQuoteService(),
    onSeeAllSchedule: onSeeAllSchedule,
    onSeeAllTasks: onSeeAllTasks,
  );

  final providers = [
    if (auth != null) Provider<AuthService>.value(value: auth),
    if (scheduleProvider != null)
      ChangeNotifierProvider<ScheduleProvider>.value(value: scheduleProvider),
    if (taskProvider != null)
      ChangeNotifierProvider<TaskProvider>.value(value: taskProvider),
  ];

  await tester.pumpWidget(
    providers.isEmpty
        ? MaterialApp(home: home)
        : MultiProvider(
            providers: providers,
            child: MaterialApp(home: home),
          ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _scrollHomeTo(WidgetTester tester, Finder target) async {
  final listView = find.descendant(
    of: find.byType(HomeScreen),
    matching: find.byType(ListView),
  );
  await tester.dragUntilVisible(target, listView, const Offset(0, -180));
  await tester.pump();
}

void main() {
  testWidgets(
    'Jadwal Hari Ini memfilter hari aktif, mengurutkan jam mulai, dan menangani ruangan kosong',
    (tester) async {
      final auth = _FakeAuthService(
        currentUser: _FakeUser(uid: 'u1', displayName: 'Ayu'),
      );
      final scheduleProvider = _FakeScheduleProvider(
        initialSchedules: const [
          ScheduleModel(
            id: 's-late',
            subject: 'Basis Data',
            day: 1, // Senin (_fixedNow)
            startTime: '13:00',
            endTime: '14:40',
            color: 0xFF4CAF50,
            room: '',
          ),
          ScheduleModel(
            id: 's-early',
            subject: 'Kecerdasan Buatan',
            day: 1, // Senin (_fixedNow)
            startTime: '08:00',
            endTime: '09:40',
            color: 0xFF2196F3,
            room: 'Ruang 301',
          ),
          ScheduleModel(
            id: 's-other-day',
            subject: 'Jaringan Komputer',
            day: 2, // Selasa (bukan hari ini)
            startTime: '09:00',
            endTime: '10:40',
            color: 0xFFFF9800,
            room: 'Lab Jarkom',
          ),
        ],
      );
      final taskProvider = _FakeTaskProvider();
      addTearDown(() {
        scheduleProvider.dispose();
        taskProvider.dispose();
      });

      await _pumpHome(
        tester,
        auth: auth,
        scheduleProvider: scheduleProvider,
        taskProvider: taskProvider,
      );

      expect(scheduleProvider.startListeningCalls, 1);
      expect(find.text('Selamat Pagi,\nAyu'), findsOneWidget);
      expect(find.text('Kecerdasan Buatan'), findsOneWidget);
      expect(find.text('08:00–09:40'), findsOneWidget);
      expect(find.text('Ruang 301'), findsOneWidget);

      await _scrollHomeTo(tester, find.text('Basis Data'));
      expect(find.text('Basis Data'), findsOneWidget);
      expect(find.text('13:00–14:40'), findsOneWidget);
      expect(find.text('Ruangan belum ditentukan'), findsOneWidget);
      expect(find.text('Jaringan Komputer'), findsNothing);

      // Pastikan Kecerdasan Buatan tampil di atas Basis Data.
      final topEarly = tester.getTopLeft(find.text('Kecerdasan Buatan')).dy;
      final topLate = tester.getTopLeft(find.text('Basis Data')).dy;
      expect(topEarly, lessThan(topLate));
    },
  );

  testWidgets(
    'Jadwal Hari Ini menangani loading, empty, dan error + retry',
    (tester) async {
      final auth = _FakeAuthService(
        currentUser: _FakeUser(uid: 'u1', displayName: 'Ayu'),
      );
      final scheduleProvider = _FakeScheduleProvider(
        isLoading: true,
        clearErrorOnForceRetry: true,
      );
      final taskProvider = _FakeTaskProvider();
      addTearDown(() {
        scheduleProvider.dispose();
        taskProvider.dispose();
      });

      await _pumpHome(
        tester,
        auth: auth,
        scheduleProvider: scheduleProvider,
        taskProvider: taskProvider,
      );

      expect(find.byKey(const Key('home-schedule-loading')), findsOneWidget);

      scheduleProvider.setLoading(false);
      await tester.pump();
      expect(find.text('Tidak ada jadwal kuliah hari ini'), findsOneWidget);

      scheduleProvider.setError('Gagal mengambil jadwal.');
      await tester.pump();
      expect(find.byKey(const Key('home-schedule-error')), findsOneWidget);
      expect(find.text('Gagal mengambil jadwal.'), findsOneWidget);

      await _scrollHomeTo(
        tester,
        find.descendant(
          of: find.byKey(const Key('home-schedule-error')),
          matching: find.text('Coba lagi'),
        ),
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('home-schedule-error')),
          matching: find.text('Coba lagi'),
        ),
      );
      await tester.pump();

      expect(scheduleProvider.startListeningForceArgs.last, isTrue);
      expect(find.text('Tidak ada jadwal kuliah hari ini'), findsOneWidget);
    },
  );

  testWidgets(
    'Tugas Terdekat hanya menampilkan max 3 tugas belum selesai terurut deadline + status Terlambat',
    (tester) async {
      final auth = _FakeAuthService(
        currentUser: _FakeUser(uid: 'u1', displayName: 'Ayu'),
      );
      final scheduleProvider = _FakeScheduleProvider();
      final taskProvider = _FakeTaskProvider(
        initialTasks: [
          _task(
            id: 't-done',
            title: 'Sudah Beres',
            deadline: DateTime(2026, 12, 6, 8, 0),
            isDone: true,
          ),
          _task(
            id: 't-late',
            title: 'Tugas Terlewat',
            subject: '',
            deadline: DateTime(2026, 12, 6, 20, 0), // Kemarin sebelum _fixedNow
          ),
          _task(
            id: 't-today',
            title: 'Laporan Harian',
            subject: 'PKB',
            deadline: DateTime(2026, 12, 7, 23, 59), // Hari ini
          ),
          _task(
            id: 't-tomorrow',
            title: 'Kuis Besok',
            subject: 'Basis Data',
            deadline: DateTime(2026, 12, 8, 9, 30), // Besok
          ),
          _task(
            id: 't-fourth',
            title: 'Tugas Keempat',
            subject: 'Jarkom',
            deadline: DateTime(2026, 12, 12, 12, 0), // Harus terpotong limit 3
          ),
        ],
      );
      addTearDown(() {
        scheduleProvider.dispose();
        taskProvider.dispose();
      });

      await _pumpHome(
        tester,
        auth: auth,
        scheduleProvider: scheduleProvider,
        taskProvider: taskProvider,
      );

      await _scrollHomeTo(tester, find.text('Kuis Besok'));

      expect(find.text('Sudah Beres'), findsNothing);
      expect(find.text('Tugas Keempat'), findsNothing);

      expect(find.text('Tugas Terlewat'), findsOneWidget);
      expect(find.text('Kemarin, 20.00'), findsOneWidget);
      expect(find.text('Terlambat'), findsOneWidget);

      expect(find.text('Laporan Harian'), findsOneWidget);
      expect(find.text('• PKB'), findsOneWidget);
      expect(find.text('Hari ini, 23.59'), findsOneWidget);

      expect(find.text('Kuis Besok'), findsOneWidget);
      expect(find.text('• Basis Data'), findsOneWidget);
      expect(find.text('Besok, 09.30'), findsOneWidget);
      expect(find.text('Belum selesai'), findsNWidgets(2));

      // Urutan vertikal sesuai deadline terdekat.
      final y1 = tester.getTopLeft(find.text('Tugas Terlewat')).dy;
      final y2 = tester.getTopLeft(find.text('Laporan Harian')).dy;
      final y3 = tester.getTopLeft(find.text('Kuis Besok')).dy;
      expect(y1, lessThan(y2));
      expect(y2, lessThan(y3));
    },
  );

  testWidgets(
    'Tugas Terdekat menangani loading, empty, all-done, dan error + retry',
    (tester) async {
      final auth = _FakeAuthService(
        currentUser: _FakeUser(uid: 'u1', displayName: 'Ayu'),
      );
      final scheduleProvider = _FakeScheduleProvider();
      final taskProvider = _FakeTaskProvider(deferInitialEmit: true);
      addTearDown(() {
        scheduleProvider.dispose();
        taskProvider.dispose();
      });

      await _pumpHome(
        tester,
        auth: auth,
        scheduleProvider: scheduleProvider,
        taskProvider: taskProvider,
      );

      await _scrollHomeTo(tester, find.byKey(const Key('home-tasks-loading')));
      expect(find.byKey(const Key('home-tasks-loading')), findsOneWidget);

      // Total tugas 0 -> "Belum ada tugas"
      taskProvider.emitTasks(const []);
      await tester.pump();
      expect(find.text('Belum ada tugas'), findsOneWidget);

      // Semua tugas selesai -> "Semua tugas sudah selesai"
      taskProvider.emitTasks([
        _task(
          id: 't1',
          title: 'Selesai',
          deadline: DateTime(2026, 12, 8, 10, 0),
          isDone: true,
        ),
      ]);
      await tester.pump();
      expect(find.text('Semua tugas sudah selesai'), findsOneWidget);

      // Error stream -> tampil error & Coba lagi memanggil refresh()
      taskProvider.emitError(StateError('koneksi terputus'));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('home-tasks-error')), findsOneWidget);

      await _scrollHomeTo(
        tester,
        find.descendant(
          of: find.byKey(const Key('home-tasks-error')),
          matching: find.text('Coba lagi'),
        ),
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('home-tasks-error')),
          matching: find.text('Coba lagi'),
        ),
      );
      await tester.pump();
      expect(taskProvider.refreshCalls, 1);
    },
  );

  testWidgets(
    'Centang checkbox tugas memanggil setTaskDone, mendukung Batal (Undo), dan menangani error',
    (tester) async {
      final auth = _FakeAuthService(
        currentUser: _FakeUser(uid: 'u1', displayName: 'Ayu'),
      );
      final scheduleProvider = _FakeScheduleProvider();
      final taskProvider = _FakeTaskProvider(
        initialTasks: [
          _task(
            id: 't1',
            title: 'Resume Bab 1',
            deadline: DateTime(2026, 12, 7, 20, 0),
          ),
        ],
      );
      addTearDown(() {
        scheduleProvider.dispose();
        taskProvider.dispose();
      });

      await _pumpHome(
        tester,
        auth: auth,
        scheduleProvider: scheduleProvider,
        taskProvider: taskProvider,
      );

      await _scrollHomeTo(tester, find.text('Resume Bab 1'));

      // Uji kunci checkbox saat proses update berjalan.
      final gate = Completer<void>();
      taskProvider.toggleGate = gate;
      await tester.tap(find.byType(Checkbox).first);
      await tester.pump();

      final disabledCheckbox = tester.widget<Checkbox>(
        find.byType(Checkbox).first,
      );
      expect(disabledCheckbox.onChanged, isNull);

      taskProvider.toggleGate = null;
      gate.complete();
      await tester.pumpAndSettle();

      expect(taskProvider.toggleCalls, [
        (uid: 'u1', taskId: 't1', isDone: true),
      ]);
      expect(find.text('Resume Bab 1'), findsNothing);
      expect(find.text('Semua tugas sudah selesai'), findsOneWidget);
      expect(
        find.text('Tugas "Resume Bab 1" ditandai selesai'),
        findsOneWidget,
      );

      // Tekan Batal pada SnackBar -> memanggil setTaskDone(..., isDone: false).
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      expect(taskProvider.toggleCalls.last, (
        uid: 'u1',
        taskId: 't1',
        isDone: false,
      ));
      expect(find.text('Resume Bab 1'), findsOneWidget);

      // Uji error FirebaseException saat toggle.
      taskProvider.nextToggleError = FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Akses ditolak',
      );
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();

      expect(
        find.text('Gagal mengubah status tugas: Akses ditolak'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'FAB membuka TaskFormScreen, Lihat Semua memanggil callback, dan pull-to-refresh menyinkronkan data',
    (tester) async {
      final auth = _FakeAuthService(
        currentUser: _FakeUser(uid: 'u1', email: 'budi.santoso@kampus.ac.id'),
      );
      final scheduleProvider = _FakeScheduleProvider();
      final taskProvider = _FakeTaskProvider();
      final quoteService = _FakeQuoteService();
      var scheduleSeeAllCount = 0;
      var tasksSeeAllCount = 0;
      addTearDown(() {
        scheduleProvider.dispose();
        taskProvider.dispose();
      });

      await _pumpHome(
        tester,
        auth: auth,
        scheduleProvider: scheduleProvider,
        taskProvider: taskProvider,
        nowProvider: () => DateTime(2026, 12, 7, 13, 0), // Siang
        quoteService: quoteService,
        onSeeAllSchedule: () => scheduleSeeAllCount++,
        onSeeAllTasks: () => tasksSeeAllCount++,
      );

      // Fallback nama dari prefix email bila displayName kosong.
      expect(find.text('Selamat Siang,\nbudi.santoso'), findsOneWidget);
      expect(quoteService.fetchCalls, 1);

      // Pull-to-refresh memicu fetch quote, startListening(force: true), dan task refresh.
      await tester.fling(
        find.descendant(
          of: find.byType(HomeScreen),
          matching: find.byType(ListView),
        ),
        const Offset(0, 300),
        1000,
      );
      await tester.pumpAndSettle();
      expect(quoteService.fetchCalls, 2);
      expect(scheduleProvider.startListeningForceArgs, contains(true));
      expect(taskProvider.refreshCalls, 1);

      // Klik Lihat Semua pada Jadwal & Tugas.
      await tester.tap(find.text('Lihat Semua >').first);
      await tester.pump();
      expect(scheduleSeeAllCount, 1);

      await _scrollHomeTo(tester, find.text('Lihat Semua >').last);
      await tester.tap(find.text('Lihat Semua >').last);
      await tester.pump();
      expect(tasksSeeAllCount, 1);

      // Klik FAB (+) -> membuka TaskFormScreen.
      await tester.tap(find.byTooltip('Tambah tugas'));
      await tester.pumpAndSettle();
      expect(find.byType(TaskFormScreen), findsOneWidget);
    },
  );

  testWidgets(
    'HomeScreen tetap aman dirender tanpa MultiProvider dan memakai fallback User',
    (tester) async {
      var tasksSeeAllCount = 0;
      await _pumpHome(
        tester,
        nowProvider: () => DateTime(2026, 12, 7, 20, 0), // Malam
        onSeeAllTasks: () => tasksSeeAllCount++,
      );

      expect(find.text('Selamat Malam,\nUser'), findsOneWidget);
      expect(find.text('Tidak ada jadwal kuliah hari ini'), findsOneWidget);

      await _scrollHomeTo(tester, find.text('Belum ada tugas'));
      expect(find.text('Belum ada tugas'), findsOneWidget);

      // Tanpa provider, FAB fallback memanggil onSeeAllTasks.
      await tester.tap(find.byTooltip('Tambah tugas'));
      await tester.pump();
      expect(tasksSeeAllCount, 1);
    },
  );

  testWidgets(
    'MainNavigation: HomeScreen, TasksScreen, dan TaskDropdown berbagi 1 stream TaskProvider tanpa macet loading',
    (tester) async {
      final auth = _FakeAuthService(
        currentUser: _FakeUser(uid: 'u1', displayName: 'Ayu'),
      );
      final today = DateTime.now().weekday;
      final scheduleProvider = _FakeScheduleProvider(
        initialSchedules: [
          ScheduleModel(
            id: 's1',
            subject: 'Pemrograman Mobile',
            day: today,
            startTime: '08:00',
            endTime: '09:40',
            color: 0xFF2196F3,
            room: 'Lab A',
          ),
        ],
      );
      final sessionProvider = _FakeSessionProvider();
      var watchCalls = 0;
      final controller = StreamController<List<TaskModel>>();
      final taskProvider = TaskProvider(
        watchRawTasks: (_) {
          watchCalls++;
          return controller.stream;
        },
      );
      addTearDown(() async {
        taskProvider.dispose();
        scheduleProvider.dispose();
        sessionProvider.dispose();
        await controller.close();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<AuthService>.value(value: auth),
            ChangeNotifierProvider<ScheduleProvider>.value(
              value: scheduleProvider,
            ),
            ChangeNotifierProvider<TaskProvider>.value(value: taskProvider),
            ChangeNotifierProvider<SessionProvider>.value(
              value: sessionProvider,
            ),
          ],
          child: const MaterialApp(home: MainNavigation()),
        ),
      );
      await tester.pump();
      await tester.pump();

      controller.add([
        _task(
          id: 't1',
          title: 'Proyek Akhir',
          subject: 'PKB',
          deadline: DateTime.now().add(const Duration(days: 1)),
        ),
      ]);
      await tester.pump();
      await tester.pump();

      // Hanya 1 upstream subscription untuk HomeScreen, TasksScreen, dan TaskDropdown.
      expect(watchCalls, 1);
      expect(find.text('Pemrograman Mobile').hitTestable(), findsOneWidget);

      await _scrollHomeTo(tester, find.text('Proyek Akhir'));
      expect(find.text('Proyek Akhir').hitTestable(), findsOneWidget);

      // Tab Tugas juga langsung menampilkan data tugas tanpa macet loading.
      await tester.tap(find.text('Tugas'));
      await tester.pump();
      expect(find.text('Proyek Akhir').hitTestable(), findsOneWidget);

      // Tab Timer (TaskDropdown) juga ikut menerima daftar tugas yang sama.
      await tester.tap(find.text('Timer'));
      await tester.pump();
      await tester.tap(find.byType(DropdownButtonFormField<TimerTaskOption?>));
      await tester.pumpAndSettle();
      expect(find.text('Proyek Akhir — PKB'), findsWidgets);

      await tester.pumpWidget(const SizedBox());
    },
  );
}
