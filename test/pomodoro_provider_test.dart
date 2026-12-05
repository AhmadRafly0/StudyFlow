import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/features/timer/providers/pomodoro_provider.dart';

void main() {
  // Durasi pilihan user disimpan statis antar instance provider; reset agar
  // setiap test berdiri sendiri.
  setUp(PomodoroProvider.resetSavedDurationsForTest);
  tearDown(PomodoroProvider.resetSavedDurationsForTest);

  group('PomodoroProvider', () {
    test('nilai awal: fase fokus 25 menit, belum berjalan, progress 0', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      expect(
        PomodoroProvider.defaultFocusDuration,
        const Duration(minutes: 25),
      );
      expect(
        PomodoroProvider.defaultBreakDuration,
        const Duration(minutes: 5),
      );
      expect(provider.focusDuration, const Duration(minutes: 25));
      expect(provider.breakDuration, const Duration(minutes: 5));
      expect(provider.phase, PomodoroPhase.focus);
      expect(provider.phaseDuration, const Duration(minutes: 25));
      expect(provider.remaining, const Duration(minutes: 25));
      expect(provider.isRunning, isFalse);
      expect(provider.hasStarted, isFalse);
      expect(provider.isPaused, isFalse);
      expect(provider.isFinished, isFalse);
      expect(provider.canStop, isFalse);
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
      expect(provider.remaining, lessThanOrEqualTo(provider.focusDuration));
      expect(
        provider.remaining,
        greaterThan(provider.focusDuration - const Duration(seconds: 5)),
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
      expect(provider.remaining, provider.focusDuration);
      expect(provider.phaseDuration, provider.focusDuration);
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
      expect(provider.remaining, provider.focusDuration);

      provider.start();
      provider.start();
      expect(provider.isRunning, isTrue);

      provider.pause();
      expect(provider.isRunning, isFalse);
    });

    test('PomodoroCompletion membawa waktu mulai, selesai, dan durasi', () {
      final startedAt = DateTime(2026, 5, 1, 8);
      final completedAt =
          startedAt.add(PomodoroProvider.defaultFocusDuration);
      final completion = PomodoroCompletion(
        startedAt: startedAt,
        completedAt: completedAt,
        duration: PomodoroProvider.defaultFocusDuration,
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

    test('setDurations mengubah durasi fokus & istirahat', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      final changed = provider.setDurations(
        focus: const Duration(minutes: 40),
        breakTime: const Duration(minutes: 10),
      );

      expect(changed, isTrue);
      expect(provider.focusDuration, const Duration(minutes: 40));
      expect(provider.breakDuration, const Duration(minutes: 10));
      expect(provider.phaseDuration, const Duration(minutes: 40));
      expect(provider.remaining, const Duration(minutes: 40));
    });

    test('setDurations menjepit durasi ke batas 1 - 180 menit', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.setDurations(
        focus: Duration.zero,
        breakTime: const Duration(minutes: 999),
      );

      expect(provider.focusDuration, PomodoroProvider.minDuration);
      expect(provider.breakDuration, PomodoroProvider.maxDuration);
      expect(provider.remaining, PomodoroProvider.minDuration);
    });

    test('setDurations diabaikan saat timer berjalan', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.start();
      final changed = provider.setDurations(
        focus: const Duration(minutes: 40),
      );
      expect(changed, isFalse);
      expect(provider.focusDuration, PomodoroProvider.defaultFocusDuration);

      provider.pause();
    });

    test('durasi pilihan terakhir dipakai instance provider berikutnya', () {
      final first = PomodoroProvider();
      first.setDurations(
        focus: const Duration(minutes: 30),
        breakTime: const Duration(minutes: 7),
      );
      first.dispose();

      final second = PomodoroProvider();
      addTearDown(second.dispose);

      expect(second.focusDuration, const Duration(minutes: 30));
      expect(second.breakDuration, const Duration(minutes: 7));
      expect(second.remaining, const Duration(minutes: 30));
    });

    test('canStop benar saat berjalan/jeda dan salah saat idle', () async {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      expect(provider.canStop, isFalse);

      provider.start();
      expect(provider.canStop, isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      provider.pause();
      expect(provider.canStop, isTrue);

      provider.stop();
      expect(provider.canStop, isFalse);
    });

    test('stop() saat idle mengembalikan null dan tetap di fase fokus', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      expect(provider.stop(), isNull);
      expect(provider.phase, PomodoroPhase.focus);
      expect(provider.remaining, provider.focusDuration);
    });

    test('stop() saat fokus berjalan mengembalikan durasi parsial', () async {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.start();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final completion = provider.stop();
      expect(completion, isNotNull);
      expect(completion!.duration, greaterThan(Duration.zero));
      expect(completion.duration, lessThan(const Duration(seconds: 5)));
      expect(completion.completedAt.isAfter(completion.startedAt), isTrue);
      expect(
        completion.duration.inMilliseconds,
        closeTo(
          completion.completedAt.difference(completion.startedAt).inMilliseconds,
          50,
        ),
      );

      // Setelah stop, timer kembali ke fase fokus siap pakai.
      expect(provider.isRunning, isFalse);
      expect(provider.phase, PomodoroPhase.focus);
      expect(provider.remaining, provider.focusDuration);
      expect(provider.hasStarted, isFalse);
    });

    test('stop() saat dijeda mengembalikan durasi yang sudah berjalan',
        () async {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.start();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      provider.pause();

      final focus = provider.focusDuration;
      final remainingAtPause = provider.remaining;
      final completion = provider.stop();

      expect(completion, isNotNull);
      expect(completion!.duration, focus - remainingAtPause);
      expect(provider.isRunning, isFalse);
      expect(provider.isPaused, isFalse);
    });

    test('fokus selesai alami memakai durasi kustom dan pindah ke istirahat',
        () {
      final provider = PomodoroProvider(
        focusDuration: const Duration(minutes: 40),
        breakDuration: const Duration(minutes: 8),
      );
      addTearDown(provider.dispose);

      PomodoroCompletion? received;
      provider.onFocusCompleted = (completion) async {
        received = completion;
      };

      provider.completePhaseForTest();

      expect(received, isNotNull);
      expect(received!.duration, const Duration(minutes: 40));
      expect(provider.phase, PomodoroPhase.breakTime);
      expect(provider.phaseDuration, const Duration(minutes: 8));
      expect(provider.remaining, const Duration(minutes: 8));
      expect(provider.isRunning, isFalse);
    });

    test('stop() saat istirahat tidak membuat sesi dan kembali ke fokus', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.completePhaseForTest();
      expect(provider.phase, PomodoroPhase.breakTime);

      final completion = provider.stop();
      expect(completion, isNull);
      expect(provider.phase, PomodoroPhase.focus);
      expect(provider.remaining, provider.focusDuration);
    });
  });
}
