import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:studyflow/core/constants/app_constants.dart';
import 'package:studyflow/features/home/main_navigation.dart';
import 'package:studyflow/features/tasks/providers/task_provider.dart';
import 'package:studyflow/features/timer/providers/pomodoro_provider.dart';
import 'package:studyflow/features/timer/providers/session_provider.dart';
import 'package:studyflow/features/timer/screens/timer_screen.dart';
import 'package:studyflow/features/timer/widgets/task_dropdown.dart';
import 'package:studyflow/models/session_model.dart';
import 'package:studyflow/models/task_model.dart';
import 'package:studyflow/services/auth_service.dart';

/// Pengganti [SessionProvider] agar layar timer bisa diuji tanpa Firebase.
class _FakeSessionProvider extends ChangeNotifier implements SessionProvider {
  _FakeSessionProvider([List<SessionModel> initial = const <SessionModel>[]])
      : _items = List<SessionModel>.of(initial);

  final List<SessionModel> _items;
  final List<({String sessionId, String title})> renameCalls =
      <({String sessionId, String title})>[];
  Object? nextRenameError;

  @override
  List<SessionModel> get sessions => List<SessionModel>.unmodifiable(_items);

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
  }) async {
    final id = 's${_items.length}';
    _items.insert(
      0,
      SessionModel(
        id: id,
        title: title,
        startTime: startedAt,
        date: completedAt,
        durationSeconds: durationSeconds ?? durationMinutes * 60,
        durationMinutes: durationMinutes,
        taskId: taskId,
      ),
    );
    notifyListeners();
    return id;
  }

  @override
  Future<void> renameSession(String sessionId, String title) async {
    final error = nextRenameError;
    if (error != null) {
      nextRenameError = null;
      throw error;
    }
    renameCalls.add((sessionId: sessionId, title: title));
    final clean = title.trim();
    final resolved = clean.isEmpty ? AppConstants.defaultSessionTitle : clean;
    final index = _items.indexWhere((s) => s.id == sessionId);
    if (index != -1) {
      _items[index] = _items[index].copyWith(title: resolved);
      notifyListeners();
    }
  }

  @override
  Future<void> deleteSession(String sessionId) async {}

  @override
  void clear() {
    _items.clear();
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Pengganti [TaskProvider]: mengalirkan daftar tugas seperti stream Firestore.
class _FakeTaskProvider extends ChangeNotifier implements TaskProvider {
  _FakeTaskProvider([List<TaskModel> initial = const <TaskModel>[]])
      : _tasks = List<TaskModel>.of(initial);

  final List<TaskModel> _tasks;
  final StreamController<List<TaskModel>> _controller =
      StreamController<List<TaskModel>>.broadcast();

  @override
  Stream<List<TaskModel>> tasksFor(String uid) async* {
    // Snapshot awal lalu ikuti perubahan berikutnya (mirip stream Firestore).
    yield List<TaskModel>.of(_tasks);
    yield* _controller.stream;
  }

  void add(List<TaskModel> tasks) {
    _tasks
      ..clear()
      ..addAll(tasks);
    _controller.add(List<TaskModel>.of(_tasks));
  }

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUser implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService implements AuthService {
  _FakeAuthService(this.currentUser);

  @override
  final User? currentUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

TaskModel _task({
  required String id,
  required String title,
  required String subject,
}) {
  return TaskModel(
    id: id,
    title: title,
    subject: subject,
    deadline: DateTime(2026, 12, 10),
    createdAt: DateTime(2026, 12, 1),
  );
}

SessionModel _sampleSession({String title = 'Untitled'}) {
  return SessionModel(
    id: 's1',
    title: title,
    date: DateTime(2026, 12, 6, 10, 0),
    durationMinutes: 25,
    durationSeconds: 1500,
  );
}

Widget _timerScreenUnderTest({
  _FakeSessionProvider? session,
  _FakeTaskProvider? tasks,
  String? uid,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<SessionProvider>.value(
        value: session ?? _FakeSessionProvider(),
      ),
      if (tasks != null)
        ChangeNotifierProvider<TaskProvider>.value(value: tasks),
      if (uid != null)
        Provider<AuthService>.value(value: _FakeAuthService(_FakeUser(uid))),
    ],
    child: const MaterialApp(home: TimerScreen()),
  );
}

void main() {
  setUp(PomodoroProvider.resetSavedDurationForTest);
  tearDown(PomodoroProvider.resetSavedDurationForTest);

  testWidgets(
    'TimerScreen menampilkan timer 25:00 dan tombol Mulai/Jeda/Stop/Ulang bekerja',
    (tester) async {
      await tester.pumpWidget(_timerScreenUnderTest());
      // Beri kesempatan callback post-frame (startListening) berjalan.
      await tester.pump();

      // Kondisi awal: timer 25 menit, tombol lengkap.
      expect(find.text('Waktu Belajar'), findsOneWidget);
      expect(find.text('25:00'), findsOneWidget);
      expect(find.text('Mulai'), findsOneWidget);
      expect(find.text('Jeda'), findsOneWidget);
      expect(find.text('Stop'), findsOneWidget);
      expect(find.text('Ulang'), findsOneWidget);
      expect(find.text('Atur Durasi'), findsOneWidget);
      expect(find.text('0 sesi'), findsOneWidget);

      // Tekan Mulai: timer berjalan, tombol Jeda aktif.
      await tester.tap(find.text('Mulai'));
      await tester.pump();
      final pauseButton = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Jeda'),
      );
      expect(pauseButton.onPressed, isNotNull);

      // Tekan Jeda: hitung mundur berhenti dan tombol Mulai menjadi "Lanjut".
      await tester.tap(find.text('Jeda'));
      await tester.pump();
      expect(find.text('Lanjut'), findsOneWidget);

      // Tekan Ulang: kembali ke 25:00 dan berhenti.
      await tester.tap(find.text('Ulang'));
      await tester.pump();
      expect(find.text('Mulai'), findsOneWidget);
      expect(find.text('25:00'), findsOneWidget);

      // Bersihkan tree agar provider + ticker di-dispose (tidak ada pending
      // timer yang menggagalkan test).
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'MainNavigation menampilkan TimerScreen di tab Timer dan menjaga state saat pindah tab',
    (tester) async {
      await tester.pumpWidget(_mainNavigationUnderTest());
      await tester.pump();

      // Buka tab Timer lewat bottom navigation bar.
      await tester.tap(find.text('Timer'));
      await tester.pump();

      expect(find.text('Layar Timer sedang dikerjakan'), findsNothing);
      expect(find.text('Timer Belajar').hitTestable(), findsOneWidget);
      expect(find.text('25:00').hitTestable(), findsOneWidget);
      expect(find.text('Mulai').hitTestable(), findsOneWidget);

      // Jalankan timer lalu berpindah ke tab Lainnya dan kembali ke Timer.
      await tester.tap(find.text('Mulai'));
      await tester.pump();

      await tester.tap(find.text('Lainnya'));
      await tester.pump();
      expect(find.text('Catatan Belajar').hitTestable(), findsOneWidget);
      expect(find.text('Timer Belajar').hitTestable(), findsNothing);

      await tester.tap(find.text('Timer'));
      await tester.pump();
      expect(find.text('Timer Belajar').hitTestable(), findsOneWidget);

      // State timer tetap berjalan (tidak ter-reset saat berpindah tab).
      final startButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Mulai'),
      );
      final pauseButton = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Jeda'),
      );
      expect(startButton.onPressed, isNull);
      expect(pauseButton.onPressed, isNotNull);

      // Bersihkan tree agar provider + ticker di-dispose.
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Atur Durasi mengubah hitung mundur sesuai input user',
    (tester) async {
      await tester.pumpWidget(_timerScreenUnderTest());
      await tester.pump();

      await tester.tap(find.text('Atur Durasi'));
      await tester.pumpAndSettle();
      expect(find.text('Atur Durasi Timer'), findsOneWidget);

      final fields = find.byType(TextFormField);
      expect(fields, findsOneWidget);
      await tester.enterText(fields, '30');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // Hitung mundur mengikuti durasi baru dan info durasi diperbarui.
      expect(find.text('30:00'), findsOneWidget);
      expect(find.textContaining('30 menit'), findsWidgets);

      // Mulai tetap bisa dijalankan dengan durasi baru.
      await tester.tap(find.text('Mulai'));
      await tester.pump();
      expect(find.text('30:00'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Stop menghentikan timer dan mengembalikan hitung mundur ke durasi penuh',
    (tester) async {
      await tester.pumpWidget(_timerScreenUnderTest());
      await tester.pump();

      // Stop nonaktif saat timer belum berjalan.
      final idleStop = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Stop'),
      );
      expect(idleStop.onPressed, isNull);

      await tester.tap(find.text('Mulai'));
      await tester.pump();
      final runningStop = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Stop'),
      );
      expect(runningStop.onPressed, isNotNull);

      // Stop sesi yang baru berjalan beberapa saat (< 1 menit).
      await tester.tap(find.text('Stop'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('25:00'), findsOneWidget);
      expect(find.text('Mulai'), findsOneWidget);
      expect(find.textContaining('terlalu singkat'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Dropdown tugas membaca daftar tugas dari TaskProvider (halaman Tugas)',
    (tester) async {
      final fakeTasks = _FakeTaskProvider(<TaskModel>[
        _task(id: 't1', title: 'PR Kalkulus', subject: 'PST'),
      ]);
      addTearDown(fakeTasks.dispose);

      await tester.pumpWidget(
        _timerScreenUnderTest(tasks: fakeTasks, uid: 'u1'),
      );
      await tester.pumpAndSettle();

      // Buka dropdown: tugas yang dibuat di halaman Tugas tampil di sini.
      await tester.tap(find.byType(DropdownButtonFormField<TimerTaskOption?>));
      await tester.pumpAndSettle();
      expect(find.text('PR Kalkulus — PST'), findsWidgets);

      await tester.tap(find.text('PR Kalkulus — PST').last);
      await tester.pumpAndSettle();
      expect(find.text('PR Kalkulus — PST'), findsOneWidget);

      // Tugas baru yang ditambahkan di halaman Tugas langsung ikut muncul
      // (sumber data realtime, bukan muat sekali).
      fakeTasks.add(<TaskModel>[
        _task(id: 't1', title: 'PR Kalkulus', subject: 'PST'),
        _task(id: 't2', title: 'Laporan PKM', subject: 'PJM'),
      ]);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButtonFormField<TimerTaskOption?>));
      await tester.pumpAndSettle();
      expect(find.text('Laporan PKM — PJM'), findsWidgets);

      await tester.tap(find.text('Laporan PKM — PJM').last);
      await tester.pumpAndSettle();
      expect(find.text('Laporan PKM — PJM'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'edit judul riwayat sesi lalu tekan Simpan memperbarui judul tanpa error framework/dispose',
    (tester) async {
      final sessionProvider = _FakeSessionProvider([_sampleSession()]);
      addTearDown(sessionProvider.dispose);

      await tester.pumpWidget(_timerScreenUnderTest(session: sessionProvider));
      await tester.pumpAndSettle();

      expect(find.text('Untitled'), findsOneWidget);

      await tester.tap(find.byTooltip('Ubah judul'));
      await tester.pumpAndSettle();
      expect(find.text('Ubah Judul Sesi'), findsOneWidget);

      final titleField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(titleField, 'Kalkulus Lanjut');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Simpan'),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(sessionProvider.renameCalls, [
        (sessionId: 's1', title: 'Kalkulus Lanjut'),
      ]);
      expect(find.text('Kalkulus Lanjut'), findsOneWidget);
      expect(find.text('Untitled'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'edit judul riwayat sesi lalu submit lewat tombol Done keyboard berhasil tanpa error',
    (tester) async {
      final sessionProvider = _FakeSessionProvider([_sampleSession()]);
      addTearDown(sessionProvider.dispose);

      await tester.pumpWidget(_timerScreenUnderTest(session: sessionProvider));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Ubah judul'));
      await tester.pumpAndSettle();

      final titleField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(titleField, 'Algoritma');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(sessionProvider.renameCalls, [
        (sessionId: 's1', title: 'Algoritma'),
      ]);
      expect(find.text('Algoritma'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'edit judul riwayat sesi lalu tekan Batal tidak memanggil renameSession dan tidak memicu error',
    (tester) async {
      final sessionProvider = _FakeSessionProvider([_sampleSession()]);
      addTearDown(sessionProvider.dispose);

      await tester.pumpWidget(_timerScreenUnderTest(session: sessionProvider));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Ubah judul'));
      await tester.pumpAndSettle();

      final titleField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(titleField, 'Perubahan Dibatalkan');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Batal'),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(sessionProvider.renameCalls, isEmpty);
      expect(find.text('Untitled'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'gagal renameSession menampilkan SnackBar error tanpa crash',
    (tester) async {
      final sessionProvider = _FakeSessionProvider([_sampleSession()])
        ..nextRenameError = StateError('gagal simpan');
      addTearDown(sessionProvider.dispose);

      await tester.pumpWidget(_timerScreenUnderTest(session: sessionProvider));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Ubah judul'));
      await tester.pumpAndSettle();

      final titleField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(titleField, 'Fisika');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Simpan'),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.text('Gagal menyimpan judul. Coba lagi.'),
        findsOneWidget,
      );
      expect(find.text('Untitled'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );
}

// Helper kecil untuk menguji tab Timer di dalam MainNavigation.
Widget _mainNavigationUnderTest() {
  return ChangeNotifierProvider<SessionProvider>.value(
    value: _FakeSessionProvider(),
    child: const MaterialApp(home: MainNavigation()),
  );
}
