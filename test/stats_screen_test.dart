import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/features/stats/providers/stats_provider.dart';
import 'package:studyflow/features/stats/screens/stats_screen.dart';
import 'package:studyflow/models/session_model.dart';
import 'package:studyflow/models/task_model.dart';

/// Waktu acuan statistik agar hasil agregasi deterministik.
final DateTime _fixedNow = DateTime(2026, 11, 29, 12);

/// Sesi belajar pada hari acuan (29 Nov 2026).
SessionModel _session(int minutes, {String id = 's'}) => SessionModel(
  id: id,
  date: DateTime(2026, 11, 29, 9),
  durationMinutes: minutes,
);

/// Tugas ringkas; hanya [isDone] yang memengaruhi statistik.
TaskModel _task(String id, {bool isDone = false}) => TaskModel(
  id: id,
  title: 'Tugas $id',
  subject: 'Umum',
  deadline: DateTime(2026, 11, 30),
  isDone: isDone,
  createdAt: DateTime(2026, 11, 1),
);

/// Tiga tugas: dua selesai, satu belum (67%).
List<TaskModel> _twoDoneOnePending() => <TaskModel>[
  _task('t1', isDone: true),
  _task('t2', isDone: true),
  _task('t3'),
];

/// Sumber data statistik tiruan berbasis [StreamController].
///
/// Controller baru dibuat setiap [watchSessions]/[watchTasks] dipanggil agar
/// skenario retry (refresh membuat subscription baru) bisa dikendalikan test.
class _FakeStatsDataSource implements StatsDataSource {
  final List<StreamController<List<SessionModel>>> sessionControllers =
      <StreamController<List<SessionModel>>>[];
  final List<StreamController<List<TaskModel>>> taskControllers =
      <StreamController<List<TaskModel>>>[];

  StreamController<List<SessionModel>> get sessionController =>
      sessionControllers.last;

  StreamController<List<TaskModel>> get taskController => taskControllers.last;

  @override
  Stream<List<SessionModel>> watchSessions() {
    final controller = StreamController<List<SessionModel>>.broadcast();
    sessionControllers.add(controller);
    return controller.stream;
  }

  @override
  Stream<List<TaskModel>> watchTasks() {
    final controller = StreamController<List<TaskModel>>.broadcast();
    taskControllers.add(controller);
    return controller.stream;
  }

  /// Menutup seluruh controller agar tidak ada resource yang tertinggal.
  Future<void> dispose() async {
    for (final controller in sessionControllers) {
      await controller.close();
    }
    for (final controller in taskControllers) {
      await controller.close();
    }
  }
}

/// Memasang [StatsScreen] dengan provider yang disuntikkan (tanpa Firebase).
Future<void> _pumpStatsScreen(
  WidgetTester tester,
  StatsProvider provider,
) async {
  await tester.pumpWidget(MaterialApp(home: StatsScreen(provider: provider)));
  await tester.pump();
}

/// Mengirim data pada kedua stream lalu menunggu frame + animasi grafik.
Future<void> _emitData(
  WidgetTester tester,
  _FakeStatsDataSource fake, {
  required List<SessionModel> sessions,
  required List<TaskModel> tasks,
}) async {
  fake.sessionController.add(sessions);
  fake.taskController.add(tasks);
  await tester.pump();
  // Animasi batang fl_chart berdurasi 250 ms.
  await tester.pump(const Duration(milliseconds: 300));
}

/// Menunggu sampai refresh membuat subscription baru (controller bertambah).
Future<void> _waitForRefreshedSubscriptions(
  WidgetTester tester,
  _FakeStatsDataSource fake,
) async {
  for (var attempt = 0; attempt < 10; attempt++) {
    if (fake.sessionControllers.length >= 2 &&
        fake.taskControllers.length >= 2) {
      return;
    }
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  late _FakeStatsDataSource fake;
  late StatsProvider provider;

  setUp(() {
    fake = _FakeStatsDataSource();
    provider = StatsProvider(dataSource: fake, nowProvider: () => _fixedNow);
  });

  tearDown(() async {
    // Provider dibuang lebih dulu agar listener stream sudah lepas.
    provider.dispose();
    await fake.dispose();
  });

  testWidgets('menampilkan loading sebelum stream mengirim data', (
    tester,
  ) async {
    await _pumpStatsScreen(tester, provider);

    expect(find.byKey(const Key('stats-loading')), findsOneWidget);
    expect(find.byKey(const Key('stats-content')), findsNothing);
    expect(find.byKey(const Key('stats-error')), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'menampilkan ringkasan, persentase tugas, grafik, dan RefreshIndicator',
    (tester) async {
      await _pumpStatsScreen(tester, provider);
      await _emitData(
        tester,
        fake,
        sessions: <SessionModel>[
          _session(25, id: 's1'),
          _session(30, id: 's2'),
        ],
        tasks: _twoDoneOnePending(),
      );

      expect(find.byKey(const Key('stats-content')), findsOneWidget);
      // Kartu 1: total durasi 55 menit dari 2 sesi.
      expect(find.text('Total Jam Belajar Minggu Ini'), findsOneWidget);
      expect(find.text('55 mnt'), findsOneWidget);
      expect(find.textContaining('2 sesi'), findsOneWidget);
      // Kartu 2: 2 dari 3 tugas = 67%.
      expect(find.text('Persentase Tugas Selesai'), findsOneWidget);
      expect(find.text('67%'), findsOneWidget);
      expect(find.text('2 dari 3 tugas'), findsOneWidget);
      // Grafik batang tampil karena ada durasi > 0.
      expect(find.byKey(const Key('weekly-study-chart')), findsOneWidget);
      expect(find.byKey(const Key('chart-empty-state')), findsNothing);
      // Gulir ke bawah karena ListView hanya membangun item yang terlihat.
      await tester.drag(
        find.byKey(const Key('stats-content')),
        const Offset(0, -600),
      );
      await tester.pump();
      // Seksi hybrid "History Tugas" memakai data tugas asli dari stream.
      expect(find.text('History Tugas'), findsOneWidget);
      expect(find.byKey(const Key('task-history-section')), findsOneWidget);
      expect(find.text('Tugas t1'), findsOneWidget);
      expect(find.byType(RefreshIndicator), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('menampilkan empty state saat seluruh 7 hari kosong', (
    tester,
  ) async {
    await _pumpStatsScreen(tester, provider);
    await _emitData(
      tester,
      fake,
      sessions: const <SessionModel>[],
      tasks: const <TaskModel>[],
    );

    expect(find.byKey(const Key('stats-content')), findsOneWidget);
    expect(find.text('Belum ada sesi belajar'), findsOneWidget);
    expect(find.byKey(const Key('chart-empty-state')), findsOneWidget);
    expect(find.byKey(const Key('weekly-study-chart')), findsNothing);
    expect(find.text('Belum ada tugas'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('0 mnt'), findsOneWidget);
    await tester.drag(
      find.byKey(const Key('stats-content')),
      const Offset(0, -600),
    );
    await tester.pump();
    expect(find.byKey(const Key('task-history-empty')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('error stream menampilkan pesan dan tombol coba lagi', (
    tester,
  ) async {
    await _pumpStatsScreen(tester, provider);

    fake.sessionController.addError(StateError('jaringan putus'));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('stats-error')), findsOneWidget);
    expect(find.text('Gagal memuat statistik'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.byKey(const Key('stats-retry-button')), findsOneWidget);
    expect(
      find.textContaining('Gagal memuat riwayat sesi belajar'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('stats-content')), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tombol coba lagi memuat ulang data setelah error', (
    tester,
  ) async {
    await _pumpStatsScreen(tester, provider);

    final firstSessionController = fake.sessionController;
    fake.sessionController.addError(StateError('jaringan putus'));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('stats-error')), findsOneWidget);

    await tester.tap(find.byKey(const Key('stats-retry-button')));
    await _waitForRefreshedSubscriptions(tester, fake);

    // Refresh wajib berlangganan ulang ke stream baru.
    expect(fake.sessionControllers.length, greaterThanOrEqualTo(2));
    expect(fake.taskControllers.length, greaterThanOrEqualTo(2));
    expect(identical(fake.sessionController, firstSessionController), isFalse);

    await _emitData(
      tester,
      fake,
      sessions: <SessionModel>[_session(25, id: 'retry')],
      tasks: <TaskModel>[_task('t1', isDone: true)],
    );

    expect(find.byKey(const Key('stats-error')), findsNothing);
    expect(find.byKey(const Key('stats-content')), findsOneWidget);
    expect(find.text('25 mnt'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tidak overflow pada layar sempit 360dp', (tester) async {
    // 1080 x 2340 fisik dengan DPR 3.0 = 360 x 780 dp.
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await _pumpStatsScreen(tester, provider);
    await _emitData(
      tester,
      fake,
      sessions: <SessionModel>[
        _session(25, id: 's1'),
        _session(30, id: 's2'),
      ],
      tasks: _twoDoneOnePending(),
    );

    expect(find.byKey(const Key('stats-content')), findsOneWidget);
    expect(find.text('55 mnt'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });
}
