import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:studyflow/core/constants/app_constants.dart';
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
  testWidgets(
    'TimerScreen menampilkan fokus 25:00 dan tombol Mulai/Jeda/Ulang bekerja',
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
      expect(find.text('Ulang'), findsOneWidget);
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
}
