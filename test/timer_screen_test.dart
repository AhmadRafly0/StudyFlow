import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:studyflow/core/constants/app_constants.dart';
import 'package:studyflow/features/home/main_navigation.dart';
import 'package:studyflow/features/timer/providers/pomodoro_provider.dart';
import 'package:studyflow/features/timer/providers/session_provider.dart';
import 'package:studyflow/features/timer/screens/timer_screen.dart';
import 'package:studyflow/models/session_model.dart';

/// Pengganti [SessionProvider] agar layar timer bisa diuji tanpa Firebase.
class _FakeSessionProvider extends ChangeNotifier implements SessionProvider {
  final List<SessionModel> _items = <SessionModel>[];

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
  Future<void> renameSession(String sessionId, String title) async {}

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

void main() {
  setUp(PomodoroProvider.resetSavedDurationsForTest);
  tearDown(PomodoroProvider.resetSavedDurationsForTest);

  testWidgets(
    'TimerScreen menampilkan fokus 25:00 dan tombol Mulai/Jeda/Stop/Ulang bekerja',
    (tester) async {
      final fake = _FakeSessionProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider<SessionProvider>.value(
          value: fake,
          child: const MaterialApp(home: TimerScreen()),
        ),
      );
      // Beri kesempatan callback post-frame (startListening) berjalan.
      await tester.pump();

      // Kondisi awal: fase fokus 25 menit, tombol lengkap.
      expect(find.text('Waktu Fokus'), findsOneWidget);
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
      final fake = _FakeSessionProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider<SessionProvider>.value(
          value: fake,
          child: const MaterialApp(home: MainNavigation()),
        ),
      );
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
      final fake = _FakeSessionProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider<SessionProvider>.value(
          value: fake,
          child: const MaterialApp(home: TimerScreen()),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Atur Durasi'));
      await tester.pumpAndSettle();
      expect(find.text('Atur Durasi Timer'), findsOneWidget);

      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), '30');
      await tester.enterText(fields.at(1), '10');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // Hitung mundur mengikuti durasi baru dan info durasi diperbarui.
      expect(find.text('30:00'), findsOneWidget);
      expect(find.textContaining('30 menit fokus'), findsWidgets);
      expect(find.textContaining('10 menit istirahat'), findsWidgets);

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
      final fake = _FakeSessionProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider<SessionProvider>.value(
          value: fake,
          child: const MaterialApp(home: TimerScreen()),
        ),
      );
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
}
