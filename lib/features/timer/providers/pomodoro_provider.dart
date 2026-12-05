import 'dart:async';

import 'package:flutter/foundation.dart';

/// Fase sesi Pomodoro.
enum PomodoroPhase {
  /// Fase belajar fokus.
  focus,

  /// Fase istirahat setelah fokus.
  breakTime,
}

/// Data satu sesi fokus yang selesai.
///
/// Dikirim lewat [PomodoroProvider.onFocusCompleted] saat fase fokus habis
/// secara alami, dan dikembalikan oleh [PomodoroProvider.stop] saat pengguna
/// menghentikan sesi lebih awal. Dipakai layar timer untuk menyimpan sesi ke
/// koleksi `users/{uid}/sessions`.
class PomodoroCompletion {
  const PomodoroCompletion({
    required this.startedAt,
    required this.completedAt,
    required this.duration,
  });

  /// Waktu fase fokus mulai dijalankan.
  final DateTime startedAt;

  /// Waktu fase fokus selesai (alami atau dihentikan).
  final DateTime completedAt;

  /// Durasi fokus aktual. Bisa lebih pendek dari durasi fase bila pengguna
  /// menekan Stop sebelum hitung mundur selesai.
  final Duration duration;
}

/// Handler penyimpanan sesi fokus yang sudah selesai.
typedef PomodoroCompletionHandler = Future<void> Function(
  PomodoroCompletion completion,
);

/// State hitung mundur Pomodoro: Fokus dan Istirahat yang durasinya bisa diatur
/// pengguna (default 25 menit fokus dan 5 menit istirahat).
///
/// Hitung mundur memakai selisih wall clock [DateTime.now] terhadap waktu
/// berakhir fase ([_endsAt]), bukan mengurangi counter setiap tick. Ticker
/// [Timer.periodic] 1 detik hanya berfungsi sebagai pemicu repaint, sehingga
/// sisa waktu tetap benar walaupun callback ticker sempat tertunda (misalnya
/// ketika layar HP mati).
class PomodoroProvider extends ChangeNotifier {
  /// Durasi fokus default: 25 menit.
  static const Duration defaultFocusDuration = Duration(minutes: 25);

  /// Durasi istirahat default: 5 menit.
  static const Duration defaultBreakDuration = Duration(minutes: 5);

  /// Batas bawah durasi fase yang boleh diatur pengguna: 1 menit.
  static const Duration minDuration = Duration(minutes: 1);

  /// Batas atas durasi fase yang boleh diatur pengguna: 180 menit.
  static const Duration maxDuration = Duration(minutes: 180);

  /// Durasi pilihan terakhir pengguna. Disimpan statis agar pilihan tetap
  /// terpakai saat layar timer ditutup lalu dibuka kembali (selama aplikasi
  /// masih berjalan), tanpa perlu menambah dependency penyimpanan lokal.
  static Duration _savedFocusDuration = defaultFocusDuration;
  static Duration _savedBreakDuration = defaultBreakDuration;

  PomodoroProvider({Duration? focusDuration, Duration? breakDuration})
      : _focusDuration = _clampDuration(focusDuration ?? _savedFocusDuration),
        _breakDuration = _clampDuration(breakDuration ?? _savedBreakDuration) {
    _remaining = _focusDuration;
  }

  Duration _focusDuration;
  Duration _breakDuration;
  PomodoroPhase _phase = PomodoroPhase.focus;
  Duration _remaining = defaultFocusDuration;
  bool _isRunning = false;

  /// Waktu (wall clock) saat fase saat ini seharusnya berakhir.
  DateTime? _endsAt;

  /// Waktu mulai fase fokus (dipakai untuk payload penyimpanan sesi).
  DateTime? _startedAt;

  Timer? _ticker;
  bool _disposed = false;

  /// Durasi fase fokus yang sedang dipakai.
  Duration get focusDuration => _focusDuration;

  /// Durasi fase istirahat yang sedang dipakai.
  Duration get breakDuration => _breakDuration;

  /// Fase yang sedang berjalan. Awal: [PomodoroPhase.focus].
  PomodoroPhase get phase => _phase;

  /// Sisa waktu fase saat ini. Tidak pernah negatif.
  Duration get remaining => _remaining;

  /// Durasi penuh fase saat ini.
  Duration get phaseDuration =>
      _phase == PomodoroPhase.focus ? _focusDuration : _breakDuration;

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

  /// Apakah sesi bisa dihentikan (sedang berjalan atau dijeda).
  bool get canStop => _isRunning || isPaused;

  /// Durasi yang sudah berjalan pada fase saat ini.
  Duration get elapsedInPhase {
    final currentRemaining = _isRunning ? _remainingFromEndsAt() : _remaining;
    final elapsed = phaseDuration - currentRemaining;
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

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

  /// Ubah durasi fokus dan/atau istirahat sesuai keinginan pengguna.
  ///
  /// [focus] dan [breakTime] dijepit ke rentang [minDuration]..[maxDuration].
  /// Perubahan diabaikan (return `false`) saat hitung mundur sedang berjalan.
  /// Bila durasi fase yang sedang aktif berubah, sisa waktunya di-reset ke
  /// durasi baru.
  bool setDurations({Duration? focus, Duration? breakTime}) {
    if (_disposed || _isRunning) return false;

    var changed = false;

    if (focus != null) {
      final clamped = _clampDuration(focus);
      if (clamped != _focusDuration) {
        _focusDuration = clamped;
        _savedFocusDuration = clamped;
        if (_phase == PomodoroPhase.focus) {
          _remaining = _focusDuration;
          _endsAt = null;
          _startedAt = null;
        }
        changed = true;
      }
    }

    if (breakTime != null) {
      final clamped = _clampDuration(breakTime);
      if (clamped != _breakDuration) {
        _breakDuration = clamped;
        _savedBreakDuration = clamped;
        if (_phase == PomodoroPhase.breakTime) {
          _remaining = _breakDuration;
          _endsAt = null;
          _startedAt = null;
        }
        changed = true;
      }
    }

    if (changed) _notify();
    return changed;
  }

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

  /// Hentikan sesi sekarang juga (tombol Stop).
  ///
  /// Bila sedang di fase fokus dan sudah ada waktu berjalan, mengembalikan
  /// [PomodoroCompletion] berisi durasi parsial agar bisa disimpan ke riwayat.
  /// Fase istirahat hanya dihentikan tanpa completion. Setelah itu timer
  /// kembali ke fase fokus (durasi penuh) dan siap dipakai lagi.
  PomodoroCompletion? stop() {
    if (_disposed) return null;

    final now = DateTime.now();
    final currentRemaining = _isRunning ? _remainingFromEndsAt() : _remaining;

    PomodoroCompletion? completion;
    if (_phase == PomodoroPhase.focus) {
      final elapsed = _focusDuration - currentRemaining;
      final safeElapsed = elapsed.isNegative ? Duration.zero : elapsed;
      if (safeElapsed > Duration.zero) {
        completion = PomodoroCompletion(
          startedAt: _startedAt ?? now.subtract(safeElapsed),
          completedAt: now,
          duration: safeElapsed,
        );
      }
    }

    _ticker?.cancel();
    _ticker = null;
    _isRunning = false;
    _endsAt = null;
    _startedAt = null;
    _phase = PomodoroPhase.focus;
    _remaining = _focusDuration;
    _notify();
    return completion;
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

  /// Hanya untuk test: selesaikan fase saat ini secara alami tanpa menunggu
  /// hitung mundur benar-benar habis.
  void completePhaseForTest() {
    if (_disposed) return;
    _finishCurrentPhase();
  }

  /// Hanya untuk test: kembalikan durasi pilihan tersimpan ke nilai default.
  static void resetSavedDurationsForTest() {
    _savedFocusDuration = defaultFocusDuration;
    _savedBreakDuration = defaultBreakDuration;
  }

  static Duration _clampDuration(Duration value) {
    if (value < minDuration) return minDuration;
    if (value > maxDuration) return maxDuration;
    return value;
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
  /// - Fokus habis: pindah ke [PomodoroPhase.breakTime], tidak auto-start,
  ///   dan panggil [onFocusCompleted] tepat sekali.
  /// - Istirahat habis: pindah ke [PomodoroPhase.focus], tidak auto-start,
  ///   tanpa memanggil callback.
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
        startedAt: _startedAt ?? now.subtract(_focusDuration),
        completedAt: now,
        duration: _focusDuration,
      );

      _phase = PomodoroPhase.breakTime;
      _remaining = _breakDuration;
      _startedAt = null;
      _notify();
      _notifyFocusCompleted(completion);
      return;
    }

    _phase = PomodoroPhase.focus;
    _remaining = _focusDuration;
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
