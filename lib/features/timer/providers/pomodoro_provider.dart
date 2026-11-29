import 'dart:async';

import 'package:flutter/foundation.dart';

/// Fase sesi Pomodoro.
enum PomodoroPhase {
  /// Fase belajar fokus (25 menit).
  focus,

  /// Fase istirahat setelah fokus (5 menit).
  breakTime,
}

/// Data satu sesi fokus yang baru selesai secara alami.
///
/// Dikirim lewat [PomodoroProvider.onFocusCompleted] untuk disimpan oleh layar
/// timer ke koleksi `users/{uid}/sessions`.
class PomodoroCompletion {
  const PomodoroCompletion({
    required this.startedAt,
    required this.completedAt,
    required this.duration,
  });

  /// Waktu fase fokus mulai dijalankan.
  final DateTime startedAt;

  /// Waktu fase fokus tuntas.
  final DateTime completedAt;

  /// Durasi fokus aktual (normalnya [PomodoroProvider.focusDuration]).
  final Duration duration;
}

/// Handler penyimpanan sesi fokus yang sudah selesai.
typedef PomodoroCompletionHandler = Future<void> Function(
  PomodoroCompletion completion,
);

/// State hitung mundur Pomodoro: Fokus 25 menit dan Istirahat 5 menit.
///
/// Hitung mundur memakai selisih wall clock [DateTime.now] terhadap waktu
/// berakhir fase ([_endsAt]), bukan mengurangi counter setiap tick. Ticker
/// [Timer.periodic] 1 detik hanya berfungsi sebagai pemicu repaint, sehingga
/// sisa waktu tetap benar walaupun callback ticker sempat tertunda (misalnya
/// ketika layar HP mati).
class PomodoroProvider extends ChangeNotifier {
  /// Durasi fase fokus: 25 menit.
  static const Duration focusDuration = Duration(minutes: 25);

  /// Durasi fase istirahat: 5 menit.
  static const Duration breakDuration = Duration(minutes: 5);

  PomodoroPhase _phase = PomodoroPhase.focus;
  Duration _remaining = focusDuration;
  bool _isRunning = false;

  /// Waktu (wall clock) saat fase saat ini seharusnya berakhir.
  DateTime? _endsAt;

  /// Waktu mulai fase fokus (dipakai untuk payload penyimpanan sesi).
  DateTime? _startedAt;

  Timer? _ticker;
  bool _disposed = false;

  /// Fase yang sedang berjalan. Awal: [PomodoroPhase.focus].
  PomodoroPhase get phase => _phase;

  /// Sisa waktu fase saat ini. Tidak pernah negatif.
  Duration get remaining => _remaining;

  /// Durasi penuh fase saat ini (25 menit saat fokus, 5 menit saat istirahat).
  Duration get phaseDuration =>
      _phase == PomodoroPhase.focus ? focusDuration : breakDuration;

  /// Apakah ticker sedang aktif menghitung mundur.
  bool get isRunning => _isRunning;

  /// Apakah hitung mundur sudah pernah berjalan / sedang dijeda
  /// (`remaining < phaseDuration`).
  bool get hasStarted => _remaining < phaseDuration;

  /// Apakah hitung mundur sedang berhenti di tengah fase
  /// (`!isRunning && hasStarted && remaining > 0`).
  bool get isPaused =>
      !_isRunning && hasStarted && _remaining > Duration.zero;

  /// Apakah sisa waktu fase saat ini sudah habis (`remaining == 0`).
  bool get isFinished => _remaining <= Duration.zero;

  /// Porsi waktu fase yang sudah terpakai, dijepit pada rentang 0..1.
  double get progress {
    final total = phaseDuration.inMicroseconds;
    if (total <= 0) return 0;
    final used = total - _remaining.inMicroseconds;
    if (used <= 0) return 0;
    if (used >= total) return 1;
    return used / total;
  }

  /// Dipanggil TEPAT SEKALI saat fase fokus habis secara alami.
  ///
  /// Provider tidak akan meledak bila handler melempar error: error ditelan
  /// (hanya dicatat lewat [debugPrint]) supaya kegagalan Firestore tidak
  /// membuat aplikasi crash.
  PomodoroCompletionHandler? onFocusCompleted;

  /// Mulai / lanjutkan hitung mundur fase saat ini.
  void start() {
    if (_disposed || _isRunning || isFinished) return;

    final now = DateTime.now();
    _endsAt = now.add(_remaining);
    if (_phase == PomodoroPhase.focus) {
      // Waktu mulai fokus pertama kali; pause/lanjutkan tidak mengubahnya
      // supaya `startedAt` pada payload tetap waktu mulai sesi fokus.
      _startedAt ??= now;
    }

    _isRunning = true;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    _notify();
  }

  /// Hentikan hitung mundur; sisa waktu tersimpan dan bisa dilanjutkan.
  void pause() {
    if (_disposed || !_isRunning) return;

    final remaining = _remainingFromEndsAt();
    if (remaining <= Duration.zero) {
      // Waktu sudah habis tetapi ticker belum sempat menyala (mis. ticker
      // tertunda); selesaikan fase sekarang agar tidak tersangkut di 00:00.
      _finishCurrentPhase();
      return;
    }

    _ticker?.cancel();
    _ticker = null;
    _isRunning = false;
    _remaining = remaining;
    _endsAt = null;
    _notify();
  }

  /// Hentikan hitung mundur dan kembalikan fase saat ini ke durasi penuh.
  ///
  /// Tidak berpindah fase.
  void reset() {
    if (_disposed) return;

    _ticker?.cancel();
    _ticker = null;
    _isRunning = false;
    _endsAt = null;
    _remaining = phaseDuration;
    _startedAt = null;
    _notify();
  }

  /// Sisa waktu dihitung dari selisih wall clock terhadap [_endsAt].
  Duration _remainingFromEndsAt() {
    final endsAt = _endsAt;
    if (endsAt == null) return _remaining;

    final difference = endsAt.difference(DateTime.now());
    if (difference <= Duration.zero) return Duration.zero;
    // Jaga-jaga bila jam perangkat diubah mundur saat timer berjalan.
    if (difference > phaseDuration) return phaseDuration;
    return difference;
  }

  /// Ticker 1 detik: hitung sisa waktu dari wall clock lalu minta repaint.
  void _onTick() {
    if (_disposed || !_isRunning) return;

    final remaining = _remainingFromEndsAt();
    if (remaining <= Duration.zero) {
      _finishCurrentPhase();
      return;
    }
    _remaining = remaining;
    _notify();
  }

  /// Akhiri fase saat ini secara alami.
  ///
  /// - Fokus habis: pindah ke [PomodoroPhase.breakTime] 5 menit, tidak
  ///   auto-start, dan panggil [onFocusCompleted] tepat sekali.
  /// - Istirahat habis: pindah ke [PomodoroPhase.focus] 25 menit, tidak
  ///   auto-start, tanpa memanggil callback.
  void _finishCurrentPhase() {
    _ticker?.cancel();
    _ticker = null;
    _isRunning = false;
    // Fase yang baru habis: sisa waktu tepat nol (tidak pernah negatif).
    _remaining = Duration.zero;
    _endsAt = null;

    if (_phase == PomodoroPhase.focus) {
      final now = DateTime.now();
      final completion = PomodoroCompletion(
        startedAt: _startedAt ?? now.subtract(focusDuration),
        completedAt: now,
        duration: focusDuration,
      );

      _phase = PomodoroPhase.breakTime;
      _remaining = breakDuration;
      _startedAt = null;
      _notify();
      _notifyFocusCompleted(completion);
      return;
    }

    _phase = PomodoroPhase.focus;
    _remaining = focusDuration;
    _startedAt = null;
    _notify();
  }

  /// Panggil handler dengan proteksi error (tidak pernah dilempar ke UI).
  void _notifyFocusCompleted(PomodoroCompletion completion) {
    final handler = onFocusCompleted;
    if (handler == null) return;
    unawaited(_invokeHandler(handler, completion));
  }

  Future<void> _invokeHandler(
    PomodoroCompletionHandler handler,
    PomodoroCompletion completion,
  ) async {
    try {
      await handler(completion);
    } catch (error) {
      debugPrint('PomodoroProvider.onFocusCompleted gagal: $error');
    }
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _ticker = null;
    onFocusCompleted = null;
    super.dispose();
  }
}
