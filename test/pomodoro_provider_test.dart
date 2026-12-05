import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/features/timer/providers/pomodoro_provider.dart';

void main() {
  // Durasi pilihan user disimpan statis antar instance provider; reset agar
  // setiap test berdiri sendiri.
  setUp(PomodoroProvider.resetSavedDurationForTest);
  tearDown(PomodoroProvider.resetSavedDurationForTest);

  group('PomodoroProvider', () {
    test('nilai awal: durasi 25 menit, belum berjalan, progress 0', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      expect(PomodoroProvider.defaultDuration, const Duration(minutes: 25));
      expect(provider.duration, const Duration(minutes: 25));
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
      expect(provider.remaining, lessThanOrEqualTo(provider.duration));
      expect(
        provider.remaining,
        greaterThan(provider.duration - const Duration(seconds: 5)),
      );
      expect(provider.progress, lessThan(0.01));
    });

    test('reset() mengembalikan sisa waktu ke durasi penuh dan berhenti',
        () async {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.start();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      provider.pause();
      expect(provider.hasStarted, isTrue);

      provider.reset();
      expect(provider.isRunning, isFalse);
      expect(provider.remaining, provider.duration);
      expect(provider.hasStarted, isFalse);
      expect(provider.isPaused, isFalse);
      expect(provider.isFinished, isFalse);
      expect(provider.progress, 0.0);
    });

    test('pause() sebelum start() dan start() berulang aman', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.pause();
      expect(provider.isRunning, isFalse);
      expect(provider.remaining, provider.duration);

      provider.start();
      provider.start();
      expect(provider.isRunning, isTrue);

      provider.pause();
      expect(provider.isRunning, isFalse);
    });

    test('PomodoroCompletion membawa waktu mulai, selesai, dan durasi', () {
      final startedAt = DateTime(2026, 5, 1, 8);
      final completedAt = startedAt.add(PomodoroProvider.defaultDuration);
      final completion = PomodoroCompletion(
        startedAt: startedAt,
        completedAt: completedAt,
        duration: PomodoroProvider.defaultDuration,
      );

      expect(completion.startedAt, startedAt);
      expect(completion.completedAt, completedAt);
      expect(completion.duration, const Duration(minutes: 25));
    });

    test('onCompleted bisa dipasang dan dilepas', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.onCompleted = (completion) async {};
      expect(provider.onCompleted, isNotNull);

      provider.onCompleted = null;
      expect(provider.onCompleted, isNull);
    });

    test('setDuration mengubah durasi timer', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      final changed = provider.setDuration(const Duration(minutes: 40));

      expect(changed, isTrue);
      expect(provider.duration, const Duration(minutes: 40));
      expect(provider.remaining, const Duration(minutes: 40));
    });

    test('setDuration menjepit durasi ke batas 1 - 180 menit', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.setDuration(Duration.zero);
      expect(provider.duration, PomodoroProvider.minDuration);
      expect(provider.remaining, PomodoroProvider.minDuration);

      provider.setDuration(const Duration(minutes: 999));
      expect(provider.duration, PomodoroProvider.maxDuration);
      expect(provider.remaining, PomodoroProvider.maxDuration);
    });

    test('setDuration diabaikan saat timer berjalan', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.start();
      final changed = provider.setDuration(const Duration(minutes: 40));
      expect(changed, isFalse);
      expect(provider.duration, PomodoroProvider.defaultDuration);

      provider.pause();
    });

    test('durasi pilihan terakhir dipakai instance provider berikutnya', () {
      final first = PomodoroProvider();
      first.setDuration(const Duration(minutes: 30));
      first.dispose();

      final second = PomodoroProvider();
      addTearDown(second.dispose);

      expect(second.duration, const Duration(minutes: 30));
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

    test('stop() saat idle mengembalikan null dan tetap di durasi penuh', () {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      expect(provider.stop(), isNull);
      expect(provider.remaining, provider.duration);
    });

    test('stop() saat berjalan mengembalikan durasi parsial', () async {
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

      // Setelah stop, timer kembali ke durasi penuh dan siap dipakai lagi.
      expect(provider.isRunning, isFalse);
      expect(provider.remaining, provider.duration);
      expect(provider.hasStarted, isFalse);
    });

    test('stop() saat dijeda mengembalikan durasi yang sudah berjalan',
        () async {
      final provider = PomodoroProvider();
      addTearDown(provider.dispose);

      provider.start();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      provider.pause();

      final duration = provider.duration;
      final remainingAtPause = provider.remaining;
      final completion = provider.stop();

      expect(completion, isNotNull);
      expect(completion!.duration, duration - remainingAtPause);
      expect(provider.isRunning, isFalse);
      expect(provider.isPaused, isFalse);
    });

    test('selesai alami memanggil onCompleted sekali dan reset ke durasi penuh',
        () {
      final provider = PomodoroProvider(
        duration: const Duration(minutes: 40),
      );
      addTearDown(provider.dispose);

      var callCount = 0;
      PomodoroCompletion? received;
      provider.onCompleted = (completion) async {
        callCount++;
        received = completion;
      };

      provider.completeSessionForTest();

      expect(callCount, 1);
      expect(received, isNotNull);
      expect(received!.duration, const Duration(minutes: 40));
      // Setelah selesai, timer kembali ke durasi penuh dan tidak auto-start.
      expect(provider.isRunning, isFalse);
      expect(provider.remaining, const Duration(minutes: 40));
      expect(provider.hasStarted, isFalse);
    });
  });
}
