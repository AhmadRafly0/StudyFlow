import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:studyflow/features/home/screens/home_screen.dart';
import 'package:studyflow/features/tasks/providers/task_provider.dart';
import 'package:studyflow/models/task_model.dart';
import 'package:studyflow/services/auth_service.dart';
import 'package:studyflow/services/quote_service.dart';

class _FakeUser implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  String? get displayName => 'Ayu';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFirebaseAuth implements FirebaseAuth {
  final StreamController<User?> _authController =
      StreamController<User?>.broadcast();
  User? _currentUser;

  Completer<void>? signOutGate;

  @override
  User? get currentUser => _currentUser;

  @override
  Stream<User?> authStateChanges() async* {
    yield _currentUser;
    yield* _authController.stream;
  }

  void signInAs(User user) {
    _currentUser = user;
    _authController.add(user);
  }

  @override
  Future<void> signOut() async {
    final gate = signOutGate;
    if (gate != null) {
      await gate.future;
    }
    _currentUser = null;
    _authController.add(null);
  }

  Future<void> dispose() => _authController.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeQuoteService implements QuoteService {
  @override
  Future<Quote> fetchRandomQuote() async =>
      const Quote(text: 'Terus belajar', author: 'StudyFlow');

  @override
  Quote getFallbackQuote() =>
      const Quote(text: 'Terus belajar', author: 'StudyFlow');
}

TaskModel _task({
  required String id,
  required String title,
  required DateTime deadline,
  bool isDone = false,
}) {
  return TaskModel(
    id: id,
    title: title,
    subject: 'PKB',
    deadline: deadline,
    priority: TaskPriority.medium,
    isDone: isDone,
    createdAt: DateTime(2026, 5, 1),
  );
}

void main() {
  late Map<String, int> watchCallCountByUid;
  late Map<String, int> activeListenersByUid;
  late Map<String, StreamController<List<TaskModel>>> latestControllerByUid;
  late List<StreamController<List<TaskModel>>> allControllers;
  late TaskProvider provider;

  setUp(() {
    watchCallCountByUid = <String, int>{};
    activeListenersByUid = <String, int>{};
    latestControllerByUid = <String, StreamController<List<TaskModel>>>{};
    allControllers = <StreamController<List<TaskModel>>>[];

    provider = TaskProvider(
      watchRawTasks: (uid) {
        watchCallCountByUid[uid] = (watchCallCountByUid[uid] ?? 0) + 1;
        late final StreamController<List<TaskModel>> controller;
        controller = StreamController<List<TaskModel>>(
          onListen: () {
            activeListenersByUid[uid] = (activeListenersByUid[uid] ?? 0) + 1;
          },
          onCancel: () {
            activeListenersByUid[uid] = (activeListenersByUid[uid] ?? 1) - 1;
          },
        );
        latestControllerByUid[uid] = controller;
        allControllers.add(controller);
        return controller.stream;
      },
    );
  });

  tearDown(() async {
    provider.dispose();
    for (final controller in allControllers) {
      if (!controller.isClosed) {
        await controller.close();
      }
    }
  });

  test('tasksFor melempar ArgumentError bila uid kosong', () {
    expect(() => provider.tasksFor(''), throwsArgumentError);
  });

  test(
    'tasksFor memakai 1 listener upstream dan me-replay snapshot terakhir ke subscriber baru',
    () async {
      final stream1 = provider.tasksFor('u1');
      final stream2 = provider.tasksFor('u1');
      expect(identical(stream1, stream2), isTrue);
      expect(watchCallCountByUid['u1'], 1);

      final received1 = <List<TaskModel>>[];
      final sub1 = stream1.listen(received1.add);

      // Kirim data tidak terurut -> harus terurut deadline naik.
      latestControllerByUid['u1']!.add([
        _task(id: 't2', title: 'Tugas B', deadline: DateTime(2026, 6, 12)),
        _task(id: 't1', title: 'Tugas A', deadline: DateTime(2026, 6, 10)),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(received1, hasLength(1));
      expect(received1.single.map((t) => t.id), ['t1', 't2']);

      // Subscriber kedua masuk belakangan tanpa ada snapshot baru dari upstream.
      final received2 = <List<TaskModel>>[];
      final sub2 = provider.tasksFor('u1').listen(received2.add);
      await Future<void>.delayed(Duration.zero);

      expect(watchCallCountByUid['u1'], 1);
      expect(received2, hasLength(1));
      expect(received2.single.map((t) => t.id), ['t1', 't2']);

      // Pembaruan berikutnya diterima kedua subscriber sekaligus.
      latestControllerByUid['u1']!.add([
        _task(id: 't1', title: 'Tugas A', deadline: DateTime(2026, 6, 10)),
        _task(id: 't2', title: 'Tugas B', deadline: DateTime(2026, 6, 12)),
        _task(id: 't3', title: 'Tugas C', deadline: DateTime(2026, 6, 15)),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(received1, hasLength(2));
      expect(received2, hasLength(2));
      expect(received1.last.map((t) => t.id), ['t1', 't2', 't3']);
      expect(received2.last.map((t) => t.id), ['t1', 't2', 't3']);

      await sub1.cancel();
      await sub2.cancel();
    },
  );

  test(
    'refresh memicu notifyListeners, membersihkan cache lama, dan berlangganan ulang',
    () async {
      var notifyCount = 0;
      provider.addListener(() => notifyCount++);

      final stream1 = provider.tasksFor('u1');
      final received1 = <List<TaskModel>>[];
      final errors1 = <Object>[];
      final sub1 = stream1.listen(received1.add, onError: errors1.add);

      latestControllerByUid['u1']!.addError(StateError('gagal sementara'));
      await Future<void>.delayed(Duration.zero);
      expect(errors1, hasLength(1));

      provider.refresh();
      await Future<void>.delayed(Duration.zero);

      expect(notifyCount, 1);
      expect(watchCallCountByUid['u1'], 2);

      // Stream baru tidak lagi me-replay error lama.
      final stream2 = provider.tasksFor('u1');
      expect(identical(stream1, stream2), isFalse);
      final received2 = <List<TaskModel>>[];
      final errors2 = <Object>[];
      final sub2 = stream2.listen(received2.add, onError: errors2.add);
      await Future<void>.delayed(Duration.zero);
      expect(errors2, isEmpty);
      expect(received2, isEmpty);

      // Data baru dari listener hasil refresh sampai ke subscriber baru & lama.
      latestControllerByUid['u1']!.add([
        _task(id: 't9', title: 'Tugas Baru', deadline: DateTime(2026, 7, 1)),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(received2, hasLength(1));
      expect(received2.single.single.id, 't9');
      expect(received1, hasLength(1));
      expect(received1.single.single.id, 't9');

      await sub1.cancel();
      await sub2.cancel();
    },
  );

  test(
    'clear menghentikan listener upstream, menutup stream, dan memicu notifyListeners',
    () async {
      var notifyCount = 0;
      provider.addListener(() => notifyCount++);

      var doneCalled = false;
      final sub = provider
          .tasksFor('u1')
          .listen((_) {}, onDone: () => doneCalled = true);
      await Future<void>.delayed(Duration.zero);
      expect(activeListenersByUid['u1'], 1);

      provider.clear();
      await Future<void>.delayed(Duration.zero);

      expect(notifyCount, 1);
      expect(activeListenersByUid['u1'], 0);
      expect(doneCalled, isTrue);

      // Memanggil tasksFor lagi setelah clear memulai listener baru.
      final subAfterClear = provider.tasksFor('u1').listen((_) {});
      await Future<void>.delayed(Duration.zero);
      expect(watchCallCountByUid['u1'], 2);
      expect(activeListenersByUid['u1'], 1);

      await sub.cancel();
      await subAfterClear.cancel();
    },
  );

  test('berpindah uid membatalkan listener akun sebelumnya', () async {
    var sub1Done = false;
    final sub1 = provider
        .tasksFor('u1')
        .listen((_) {}, onDone: () => sub1Done = true);
    await Future<void>.delayed(Duration.zero);
    expect(activeListenersByUid['u1'], 1);

    final received2 = <List<TaskModel>>[];
    final sub2 = provider.tasksFor('u2').listen(received2.add);
    await Future<void>.delayed(Duration.zero);

    expect(activeListenersByUid['u1'], 0);
    expect(sub1Done, isTrue);
    expect(activeListenersByUid['u2'], 1);

    latestControllerByUid['u2']!.add([
      _task(id: 'u2-t1', title: 'Akun 2', deadline: DateTime(2026, 8, 1)),
    ]);
    await Future<void>.delayed(Duration.zero);
    expect(received2.single.single.id, 'u2-t1');

    await sub1.cancel();
    await sub2.cancel();
  });

  test(
    'listener upstream dibatalkan otomatis ketika seluruh subscriber berhenti mendengarkan',
    () async {
      final sub = provider.tasksFor('u1').listen((_) {});
      await Future<void>.delayed(Duration.zero);
      expect(activeListenersByUid['u1'], 1);

      await sub.cancel();
      await Future<void>.delayed(Duration.zero);
      expect(activeListenersByUid['u1'], 0);
    },
  );

  test(
    'error lama tidak di-replay saat subscriber baru masuk setelah seluruh subscriber sebelumnya unmount',
    () async {
      final errors1 = <Object>[];
      final sub1 = provider.tasksFor('u1').listen((_) {}, onError: errors1.add);
      await Future<void>.delayed(Duration.zero);

      latestControllerByUid['u1']!.addError(StateError('permission-denied'));
      await Future<void>.delayed(Duration.zero);

      expect(errors1, hasLength(1));
      expect(activeListenersByUid['u1'], 0);

      // Simulasikan seluruh layar user di-unmount (mis. pindah ke LoginScreen).
      await sub1.cancel();
      await Future<void>.delayed(Duration.zero);

      // Simulasikan user login ulang dengan uid yang sama.
      final received2 = <List<TaskModel>>[];
      final errors2 = <Object>[];
      final sub2 = provider
          .tasksFor('u1')
          .listen(received2.add, onError: errors2.add);
      await Future<void>.delayed(Duration.zero);

      expect(watchCallCountByUid['u1'], 2);
      expect(activeListenersByUid['u1'], 1);
      expect(errors2, isEmpty);

      latestControllerByUid['u1']!.add([
        _task(
          id: 't-relogin',
          title: 'Tugas Setelah Relogin',
          deadline: DateTime(2026, 9, 1),
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(received2, hasLength(1));
      expect(received2.single.single.id, 't-relogin');

      await sub2.cancel();
    },
  );

  test(
    'tasksFor tidak memicu retry berulang otomatis ketika masih dalam status error dan listener aktif; retry hanya berjalan saat refresh',
    () async {
      final errors = <Object>[];
      final received = <List<TaskModel>>[];
      final sub = provider
          .tasksFor('u1')
          .listen(received.add, onError: errors.add);
      await Future<void>.delayed(Duration.zero);

      latestControllerByUid['u1']!.addError(StateError('permission-denied'));
      await Future<void>.delayed(Duration.zero);

      expect(errors, hasLength(1));
      expect(watchCallCountByUid['u1'], 1);

      // Rebuild UI yang memanggil tasksFor saat masih error tidak membuka
      // subscription Firestore baru secara otomatis.
      provider.tasksFor('u1');
      await Future<void>.delayed(Duration.zero);
      expect(watchCallCountByUid['u1'], 1);

      // Retry eksplisit lewat refresh() baru membuka subscription baru.
      provider.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(watchCallCountByUid['u1'], 2);

      latestControllerByUid['u1']!.add([
        _task(id: 't-ok', title: 'Berhasil', deadline: DateTime(2026, 9, 2)),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(received, hasLength(1));
      expect(received.single.single.id, 't-ok');

      await sub.cancel();
    },
  );

  test(
    'refresh tetap menjaga stream hidup meskipun hanya ada 1 listener yang berpindah dari stream lama ke stream baru',
    () async {
      final received = <List<TaskModel>>[];
      final errors = <Object>[];
      var sub = provider
          .tasksFor('u1')
          .listen(received.add, onError: errors.add);
      await Future<void>.delayed(Duration.zero);

      latestControllerByUid['u1']!.addError(StateError('error sementara'));
      await Future<void>.delayed(Duration.zero);
      expect(errors, hasLength(1));

      provider.refresh();

      // Simulasikan perilaku StreamBuilder.didUpdateWidget: unsubscribe stream
      // lama lalu langsung subscribe stream baru di frame yang sama.
      final oldCancel = sub.cancel();
      sub = provider.tasksFor('u1').listen(received.add, onError: errors.add);
      await oldCancel;
      await Future<void>.delayed(Duration.zero);

      expect(watchCallCountByUid['u1'], 2);
      expect(activeListenersByUid['u1'], 1);

      latestControllerByUid['u1']!.add([
        _task(id: 't-1l', title: 'Sukses', deadline: DateTime(2026, 9, 3)),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(received, hasLength(1));
      expect(received.single.single.id, 't-1l');

      await sub.cancel();
    },
  );

  testWidgets(
    'simulasi logout lalu login kembali dengan akun sama di HomeScreen langsung memuat tugas tanpa PERMISSION_DENIED',
    (tester) async {
      final fakeAuth = _FakeFirebaseAuth();
      final user = _FakeUser('u1');
      fakeAuth.signInAs(user);

      final taskControllers = <StreamController<List<TaskModel>>>[];
      var authTokenValid = true;
      late final TaskProvider realTaskProvider;
      realTaskProvider = TaskProvider(
        auth: fakeAuth,
        watchRawTasks: (uid) {
          late final StreamController<List<TaskModel>> controller;
          controller = StreamController<List<TaskModel>>(
            onListen: () {
              scheduleMicrotask(() {
                if (controller.isClosed) return;
                if (!authTokenValid) {
                  controller.addError(
                    FirebaseException(
                      plugin: 'cloud_firestore',
                      code: 'permission-denied',
                      message: 'Missing or insufficient permissions.',
                    ),
                  );
                } else {
                  controller.add([
                    _task(
                      id: 't-home',
                      title: 'Tugas Terdekat Aktif',
                      deadline: DateTime(2026, 12, 8, 12, 0),
                    ),
                  ]);
                }
              });
            },
          );
          taskControllers.add(controller);
          return controller.stream;
        },
      );

      final authService = AuthService(
        auth: fakeAuth,
        onSignOut: [realTaskProvider.clear],
      );

      addTearDown(() async {
        realTaskProvider.dispose();
        for (final c in taskControllers) {
          if (!c.isClosed) await c.close();
        }
        await fakeAuth.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<AuthService>.value(value: authService),
            ChangeNotifierProvider<TaskProvider>.value(value: realTaskProvider),
          ],
          child: MaterialApp(
            home: StreamBuilder<User?>(
              stream: authService.authStateChanges,
              builder: (context, snapshot) {
                if (snapshot.data != null) {
                  return HomeScreen(
                    nowProvider: () => DateTime(2026, 12, 7, 10, 0),
                    quoteService: _FakeQuoteService(),
                  );
                }
                return const Scaffold(body: Text('Halaman Login'));
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Awalnya tugas tampil normal.
      expect(find.text('Tugas Terdekat Aktif'), findsOneWidget);

      // Logout tertahan sementara frame HomeScreen masih sempat rebuild.
      final signOutGate = Completer<void>();
      fakeAuth.signOutGate = signOutGate;
      final signOutFuture = authService.signOut();
      await tester.pump();
      await tester.pump();

      // Token auth tidak valid setelah signOut native selesai.
      authTokenValid = false;
      signOutGate.complete();
      await signOutFuture;
      await tester.pumpAndSettle();

      expect(find.text('Halaman Login'), findsOneWidget);

      // Login kembali dengan akun (uid) yang sama.
      authTokenValid = true;
      fakeAuth.signInAs(user);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home-tasks-error')), findsNothing);
      expect(find.textContaining('permission-denied'), findsNothing);
      expect(find.text('Tugas Terdekat Aktif'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );
}
