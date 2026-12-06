import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:studyflow/core/constants/app_constants.dart';
import 'package:studyflow/features/home/main_navigation.dart';
import 'package:studyflow/features/home/screens/home_screen.dart';
import 'package:studyflow/features/schedule/providers/schedule_provider.dart';
import 'package:studyflow/features/schedule/screens/schedule_form_screen.dart';
import 'package:studyflow/features/schedule/screens/schedule_screen.dart';
import 'package:studyflow/features/timer/providers/session_provider.dart';
import 'package:studyflow/models/schedule_model.dart';
import 'package:studyflow/models/session_model.dart';

const List<String> _fullDayNames = <String>[
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

const List<String> _shortDayNames = <String>[
  'Sen',
  'Sel',
  'Rab',
  'Kam',
  'Jum',
  'Sab',
  'Min',
];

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
  int _nextId = 100;

  int startListeningCalls = 0;
  final List<bool> startListeningForceArgs = <bool>[];
  final List<ScheduleModel> addCalls = <ScheduleModel>[];
  final List<ScheduleModel> updateCalls = <ScheduleModel>[];
  final List<String> deleteCalls = <String>[];
  Object? nextMutationError;

  @override
  List<ScheduleModel> get schedules => List<ScheduleModel>.unmodifiable(_items);

  @override
  bool get isLoading => _isLoading;

  @override
  String? get errorMessage => _errorMessage;

  void setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void setError(String? message) {
    _errorMessage = message;
    notifyListeners();
  }

  void _throwIfConfigured() {
    final error = nextMutationError;
    if (error != null) {
      nextMutationError = null;
      throw error;
    }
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
    final result = _items.where((item) => item.day == day).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    return result;
  }

  @override
  Future<void> addSchedule(ScheduleModel schedule) async {
    _throwIfConfigured();
    final created = schedule.copyWith(id: 'sch-${_nextId++}');
    addCalls.add(created);
    _items.add(created);
    notifyListeners();
  }

  @override
  Future<void> updateSchedule(ScheduleModel schedule) async {
    _throwIfConfigured();
    updateCalls.add(schedule);
    final index = _items.indexWhere((item) => item.id == schedule.id);
    if (index != -1) {
      _items[index] = schedule;
    }
    notifyListeners();
  }

  @override
  Future<void> deleteSchedule(String scheduleId) async {
    _throwIfConfigured();
    deleteCalls.add(scheduleId);
    _items.removeWhere((item) => item.id == scheduleId);
    notifyListeners();
  }

  @override
  void clear() {
    _items.clear();
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}

List<ScheduleModel> _sampleSchedules(int today, int otherDay) {
  return <ScheduleModel>[
    ScheduleModel(
      id: 's1',
      subject: 'Algoritma & Struktur Data',
      day: today,
      startTime: '08:00',
      endTime: '09:40',
      color: 0xFF2196F3,
      room: 'Ruang 301',
    ),
    ScheduleModel(
      id: 's2',
      subject: 'Sistem Operasi',
      day: otherDay,
      startTime: '13:00',
      endTime: '14:40',
      color: 0xFF4CAF50,
      room: 'Lab B',
    ),
  ];
}

Future<void> _pumpMainNavigation(
  WidgetTester tester, {
  required _FakeScheduleProvider scheduleProvider,
  required _FakeSessionProvider sessionProvider,
}) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ScheduleProvider>.value(value: scheduleProvider),
        ChangeNotifierProvider<SessionProvider>.value(value: sessionProvider),
      ],
      child: const MaterialApp(home: MainNavigation()),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  final today = DateTime.now().weekday;
  final otherDay = today == 3 ? 4 : 3;

  testWidgets(
    'MainNavigation menampilkan ScheduleScreen di tab Jadwal tanpa navbar ganda',
    (tester) async {
      final scheduleProvider = _FakeScheduleProvider(
        initialSchedules: _sampleSchedules(today, otherDay),
      );
      final sessionProvider = _FakeSessionProvider();
      addTearDown(() {
        scheduleProvider.dispose();
        sessionProvider.dispose();
      });

      await _pumpMainNavigation(
        tester,
        scheduleProvider: scheduleProvider,
        sessionProvider: sessionProvider,
      );

      // Awalnya berada di tab Beranda, sehingga ScheduleScreen belum terlihat.
      expect(find.text('Jadwal Kuliah').hitTestable(), findsNothing);
      expect(scheduleProvider.startListeningCalls, greaterThanOrEqualTo(1));

      // Hanya ada satu NavigationBar dan satu label tab Jadwal.
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Jadwal'), findsOneWidget);

      await tester.tap(find.text('Jadwal'));
      await tester.pump();

      expect(find.text('Layar Jadwal sedang dikerjakan'), findsNothing);
      expect(find.text('Jadwal Kuliah').hitTestable(), findsOneWidget);
      expect(
        find.text('Algoritma & Struktur Data').hitTestable(),
        findsOneWidget,
      );
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Jadwal'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Tombol Lihat Semua pada Jadwal Hari Ini di Beranda berpindah ke tab Jadwal',
    (tester) async {
      final scheduleProvider = _FakeScheduleProvider(
        initialSchedules: _sampleSchedules(today, otherDay),
      );
      final sessionProvider = _FakeSessionProvider();
      addTearDown(() {
        scheduleProvider.dispose();
        sessionProvider.dispose();
      });

      await _pumpMainNavigation(
        tester,
        scheduleProvider: scheduleProvider,
        sessionProvider: sessionProvider,
      );

      final homeListView = find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byType(ListView),
      );
      final seeAllScheduleButton = find.text('Lihat Semua >').first;
      await tester.dragUntilVisible(
        seeAllScheduleButton,
        homeListView,
        const Offset(0, -150),
      );
      await tester.pump();

      await tester.tap(seeAllScheduleButton);
      await tester.pump();

      expect(find.text('Jadwal Kuliah').hitTestable(), findsOneWidget);
      expect(
        find.text('Algoritma & Struktur Data').hitTestable(),
        findsOneWidget,
      );
      final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 2);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Hari yang dipilih di tab Jadwal tetap terjaga saat berpindah tab dan kembali',
    (tester) async {
      final scheduleProvider = _FakeScheduleProvider(
        initialSchedules: _sampleSchedules(today, otherDay),
      );
      final sessionProvider = _FakeSessionProvider();
      addTearDown(() {
        scheduleProvider.dispose();
        sessionProvider.dispose();
      });

      await _pumpMainNavigation(
        tester,
        scheduleProvider: scheduleProvider,
        sessionProvider: sessionProvider,
      );

      await tester.tap(find.text('Jadwal'));
      await tester.pump();

      // Pilih hari lain melalui day selector.
      await tester.tap(
        find.descendant(
          of: find.byType(ScheduleScreen),
          matching: find.text(_shortDayNames[otherDay - 1]),
        ),
      );
      await tester.pump();

      expect(
        find.text(_fullDayNames[otherDay - 1]).hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Sistem Operasi').hitTestable(), findsOneWidget);
      expect(
        find.text('Algoritma & Struktur Data').hitTestable(),
        findsNothing,
      );

      // Pindah ke tab Lainnya lalu kembali ke tab Jadwal.
      await tester.tap(find.text('Lainnya'));
      await tester.pump();
      expect(find.text('Catatan Belajar').hitTestable(), findsOneWidget);
      expect(find.text('Jadwal Kuliah').hitTestable(), findsNothing);

      await tester.tap(find.text('Jadwal'));
      await tester.pump();

      expect(find.text('Jadwal Kuliah').hitTestable(), findsOneWidget);
      expect(
        find.text(_fullDayNames[otherDay - 1]).hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Sistem Operasi').hitTestable(), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Alur tambah jadwal lewat FAB dari MainNavigation bebas konflik Hero tag dan memvalidasi input',
    (tester) async {
      final scheduleProvider = _FakeScheduleProvider(
        initialSchedules: _sampleSchedules(today, otherDay),
      );
      final sessionProvider = _FakeSessionProvider();
      addTearDown(() {
        scheduleProvider.dispose();
        sessionProvider.dispose();
      });

      await _pumpMainNavigation(
        tester,
        scheduleProvider: scheduleProvider,
        sessionProvider: sessionProvider,
      );

      await tester.tap(find.text('Jadwal'));
      await tester.pump();

      // Pilih hari lain terlebih dahulu untuk menguji initialDay di form.
      await tester.tap(
        find.descendant(
          of: find.byType(ScheduleScreen),
          matching: find.text(_shortDayNames[otherDay - 1]),
        ),
      );
      await tester.pump();

      // Tekan FAB + dari dalam MainNavigation (IndexedStack juga memuat FAB HomeScreen).
      await tester.tap(find.byTooltip('Tambah jadwal'));
      await tester.pumpAndSettle();

      expect(find.byType(ScheduleFormScreen), findsOneWidget);
      expect(find.text('Tambah Jadwal'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ScheduleFormScreen),
          matching: find.text(_fullDayNames[otherDay - 1]),
        ),
        findsOneWidget,
      );

      // Uji validasi nama mata kuliah kosong.
      final formListView = find.descendant(
        of: find.byType(ScheduleFormScreen),
        matching: find.byType(ListView),
      );
      final saveButton = find.text('Simpan Jadwal');
      await tester.dragUntilVisible(
        saveButton,
        formListView,
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      await tester.tap(saveButton);
      await tester.pump();

      await tester.dragUntilVisible(
        find.text('Nama mata kuliah wajib diisi.'),
        formListView,
        const Offset(0, 250),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nama mata kuliah wajib diisi.'), findsOneWidget);
      expect(scheduleProvider.addCalls, isEmpty);

      // Isi form valid lalu simpan.
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Jaringan Komputer');
      await tester.pumpAndSettle();
      await tester.enterText(fields.at(1), 'Lab Jarkom');
      await tester.pumpAndSettle();

      await tester.dragUntilVisible(
        saveButton,
        formListView,
        const Offset(0, -250),
      );
      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(find.byType(ScheduleFormScreen), findsNothing);
      expect(scheduleProvider.addCalls, hasLength(1));
      expect(scheduleProvider.addCalls.single.subject, 'Jaringan Komputer');
      expect(scheduleProvider.addCalls.single.room, 'Lab Jarkom');
      expect(scheduleProvider.addCalls.single.day, otherDay);
      expect(find.text('Jaringan Komputer').hitTestable(), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'ScheduleFormScreen menolak jam selesai yang tidak lebih besar dari jam mulai',
    (tester) async {
      final scheduleProvider = _FakeScheduleProvider();
      addTearDown(scheduleProvider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<ScheduleProvider>.value(
          value: scheduleProvider,
          child: const MaterialApp(
            home: ScheduleFormScreen(
              schedule: ScheduleModel(
                id: 's-invalid-time',
                subject: 'Kalkulus',
                day: 1,
                startTime: '10:00',
                endTime: '09:00',
                color: 0xFF2196F3,
                room: 'Ruang 101',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final formListView = find.descendant(
        of: find.byType(ScheduleFormScreen),
        matching: find.byType(ListView),
      );
      final saveButton = find.text('Simpan Perubahan');
      await tester.dragUntilVisible(
        saveButton,
        formListView,
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      await tester.tap(saveButton);
      await tester.pump();

      expect(
        find.text('Jam selesai harus lebih besar dari jam mulai.'),
        findsOneWidget,
      );
      expect(scheduleProvider.updateCalls, isEmpty);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Alur edit dan hapus jadwal bekerja melalui bottom sheet opsi',
    (tester) async {
      final scheduleProvider = _FakeScheduleProvider(
        initialSchedules: _sampleSchedules(today, otherDay),
      );
      final sessionProvider = _FakeSessionProvider();
      addTearDown(() {
        scheduleProvider.dispose();
        sessionProvider.dispose();
      });

      await _pumpMainNavigation(
        tester,
        scheduleProvider: scheduleProvider,
        sessionProvider: sessionProvider,
      );

      await tester.tap(find.text('Jadwal'));
      await tester.pump();

      // Buka opsi -> Edit Jadwal.
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit Jadwal'));
      await tester.pumpAndSettle();

      expect(find.byType(ScheduleFormScreen), findsOneWidget);
      expect(find.text('Algoritma & Struktur Data'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Algoritma Lanjut');
      await tester.pumpAndSettle();
      final formListView = find.descendant(
        of: find.byType(ScheduleFormScreen),
        matching: find.byType(ListView),
      );
      final updateButton = find.text('Simpan Perubahan');
      await tester.dragUntilVisible(
        updateButton,
        formListView,
        const Offset(0, -250),
      );
      await tester.ensureVisible(updateButton);
      await tester.pumpAndSettle();
      await tester.tap(updateButton);
      await tester.pumpAndSettle();

      expect(find.byType(ScheduleFormScreen), findsNothing);
      expect(scheduleProvider.updateCalls, hasLength(1));
      expect(scheduleProvider.updateCalls.single.id, 's1');
      expect(scheduleProvider.updateCalls.single.subject, 'Algoritma Lanjut');
      expect(find.text('Algoritma Lanjut').hitTestable(), findsOneWidget);

      // Buka opsi -> Hapus Jadwal -> Batal.
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus Jadwal'));
      await tester.pumpAndSettle();

      expect(find.text('Hapus Jadwal?'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      expect(scheduleProvider.deleteCalls, isEmpty);
      expect(find.text('Algoritma Lanjut').hitTestable(), findsOneWidget);

      // Buka opsi -> Hapus Jadwal -> Konfirmasi Hapus.
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus Jadwal'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Hapus'),
        ),
      );
      await tester.pumpAndSettle();

      expect(scheduleProvider.deleteCalls, <String>['s1']);
      expect(find.text('Algoritma Lanjut'), findsNothing);
      expect(find.text('Jadwal berhasil dihapus.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'ScheduleScreen menangani ketiadaan provider, loading, empty state, dan retry error dengan aman',
    (tester) async {
      // Tanpa ScheduleProvider tetap aman dirender.
      await tester.pumpWidget(const MaterialApp(home: ScheduleScreen()));
      await tester.pump();
      expect(
        find.text('Silakan masuk untuk melihat jadwal.'),
        findsOneWidget,
      );

      // State loading -> empty -> error -> retry berhasil.
      final scheduleProvider = _FakeScheduleProvider(
        isLoading: true,
        clearErrorOnForceRetry: true,
      );
      addTearDown(scheduleProvider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<ScheduleProvider>.value(
          value: scheduleProvider,
          child: const MaterialApp(home: ScheduleScreen()),
        ),
      );
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Selesai loading namun kosong -> tampil empty state.
      scheduleProvider.setLoading(false);
      await tester.pump();

      expect(find.text('Belum Ada Jadwal'), findsOneWidget);

      // Terjadi error -> tampil pesan error dan tombol Coba Lagi.
      scheduleProvider.setError('Gagal mengambil data jadwal.');
      await tester.pump();

      expect(find.text('Gagal mengambil data jadwal.'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      await tester.tap(find.text('Coba Lagi'));
      await tester.pump();

      expect(scheduleProvider.startListeningForceArgs.last, isTrue);
      expect(find.text('Belum Ada Jadwal'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );
}
