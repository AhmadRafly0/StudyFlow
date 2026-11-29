import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/features/timer/providers/pomodoro_provider.dart';

void main() {
  group('PomodoroProvider', () {
    test('nilai awal: fase fokus 25 menit, belum berjalan, progress 0', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      expect(PomodoroProvider.focusDuration, const Duration(minutes: 25));
      expect(PomodoroProvider.breakDuration, const Duration(minutes: 5));
      expect(provider.phase, PomodoroPhase.focus);
      expect(provider.phaseDuration, const Duration(minutes: 25));
      expect(provider.remaining, const Duration(minutes: 25));
      expect(provider.isRunning, isFalse);
      expect(provider.hasStarted, isFalse);
      expect(provider.isPaused, isFalse);
      expect(provider.isFinished, isFalse);
      expect(provider.progress, 0.0);
    });

    test('start() menjalankan ticker, pause() menghentikan dan menyimpan sisa',
        () async {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.start();
      expect(provider.isRunning, isTrue);
      expect(provider.isFinished, isFalse);

      // Beri celah waktu supaya selisih wall clock pasti > 0 detik pecahan.
      await Future<void>.delayed(const Duration(milliseconds: 20));

      provider.pause();
      expect(provider.isRunning, isFalse);
      expect(provider.hasStarted, isTrue);
      expect(provider.isPaused, isTrue);
      // Sisa waktu masih dekat durasi penuh karena baru berjalan sepersekian
      // detik.
      expect(
        provider.remaining,
        lessThanOrEqualTo(PomodoroProvider.focusDuration),
      );
      expect(
        provider.remaining,
        greaterThan(
          PomodoroProvider.focusDuration - const Duration(seconds: 5),
        ),
      );
      expect(provider.progress, lessThan(0.01));
    });

    test('reset() mengembalikan fase saat ini ke durasi penuh dan berhenti',
        () async {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.start();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      provider.pause();
      expect(provider.hasStarted, isTrue);

      provider.reset();
      expect(provider.phase, PomodoroPhase.focus);
      expect(provider.isRunning, isFalse);
      expect(provider.remaining, PomodoroProvider.focusDuration);
      expect(provider.phaseDuration, PomodoroProvider.focusDuration);
      expect(provider.hasStarted, isFalse);
      expect(provider.isPaused, isFalse);
      expect(provider.isFinished, isFalse);
      expect(provider.progress, 0.0);
    });

    test('pause() sebelum start() dan start() berulang aman', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      // Belum berjalan: pause tidak mengubah apa pun.
      provider.pause();
      expect(provider.isRunning, isFalse);
      expect(provider.remaining, PomodoroProvider.focusDuration);

      provider.start();
      provider.start();
      expect(provider.isRunning, isTrue);

      provider.pause();
      expect(provider.isRunning, isFalse);
    });

    test('PomodoroCompletion membawa waktu mulai, selesai, dan durasi', () {
      final startedAt = DateTime(2026, 5, 1, 8);
      final completedAt = startedAt.add(PomodoroProvider.focusDuration);
      final completion = PomodoroCompletion(
        startedAt: startedAt,
        completedAt: completedAt,
        duration: PomodoroProvider.focusDuration,
      );

      expect(completion.startedAt, startedAt);
      expect(completion.completedAt, completedAt);
      expect(completion.duration, const Duration(minutes: 25));
    });

    test('onFocusCompleted bisa dipasang dan dilepas', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.onFocusCompleted = (completion) async {};
      expect(provider.onFocusCompleted, isNotNull);

      provider.onFocusCompleted = null;
      expect(provider.onFocusCompleted, isNull);
    });
  });
}
