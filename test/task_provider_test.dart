import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/features/tasks/providers/task_provider.dart';
import 'package:studyflow/models/task_model.dart';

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
}
