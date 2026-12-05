import 'dart:async';

import 'package:flutter/foundation.dart';

/// Data satu sesi timer yang selesai.
///
/// Dikirim lewat [PomodoroProvider.onCompleted] saat hitung mundur habis
/// secara alami, dan dikembalikan oleh [PomodoroProvider.stop] saat pengguna
/// menghentikan sesi lebih awal. Dipakai layar timer untuk menyimpan sesi ke
/// koleksi `users/{uid}/sessions`.
class PomodoroCompletion {
  const PomodoroCompletion({
    required this.startedAt,
    required this.completedAt,
    required this.duration,
  });

  /// Waktu timer mulai dijalankan.
  final DateTime startedAt;

  /// Waktu timer selesai (alami atau dihentikan).
  final DateTime completedAt;

  /// Durasi belajar aktual. Bisa lebih pendek dari durasi timer bila pengguna
  /// menekan Stop sebelum hitung mundur selesai.
  final Duration duration;
}

/// Handler penyimpanan sesi belajar yang sudah selesai.
typedef PomodoroCompletionHandler = Future<void> Function(
  PomodoroCompletion completion,
);

/// State hitung mundur timer belajar untuk mengerjakan tugas.
///
/// Hanya ada satu fase: hitung mundur belajar. Durasi bisa diatur pengguna
/// (default 25 menit, rentang 1 - 180 menit).
///
/// Hitung mundur memakai selisih wall clock [DateTime.now] terhadap waktu
/// berakhir sesi ([_endsAt]), bukan mengurangi counter setiap tick. Ticker
/// [Timer.periodic] 1 detik hanya berfungsi sebagai pemicu repaint, sehingga
/// sisa waktu tetap benar walaupun callback ticker sempat tertunda (misalnya
/// ketika layar HP mati).
class PomodoroProvider extends ChangeNotifier {
  /// Durasi timer default: 25 menit.
  static const Duration defaultDuration = Duration(minutes: 25);

  /// Batas bawah durasi timer yang boleh diatur pengguna: 1 menit.
  static const Duration minDuration = Duration(minutes: 1);

  /// Batas atas durasi timer yang boleh diatur pengguna: 180 menit.
  static const Duration maxDuration = Duration(minutes: 180);

  /// Durasi pilihan terakhir pengguna. Disimpan statis agar pilihan tetap
  /// terpakai saat layar timer ditutup lalu dibuka kembali (selama aplikasi
  /// masih berjalan), tanpa perlu menambah dependency penyimpanan lokal.
  static Duration _savedDuration = defaultDuration;

  PomodoroProvider({Duration? duration})
      : _duration = _clampDuration(duration ?? _savedDuration) {
    _remaining = _duration;
  }

  Duration _duration;
  Duration _remaining = defaultDuration;
  bool _isRunning = false;

  /// Waktu (wall clock) saat sesi seharusnya berakhir.
  DateTime? _endsAt;

  /// Waktu mulai sesi (dipakai untuk payload penyimpanan sesi).
  DateTime? _startedAt;

  Timer? _ticker;
  bool _disposed = false;

  /// Durasi timer yang sedang dipakai.
  Duration get duration => _duration;

  /// Sisa waktu sesi saat ini. Tidak pernah negatif.
  Duration get remaining => _remaining;

  /// Apakah ticker sedang aktif menghitung mundur.
  bool get isRunning => _isRunning;

  /// Apakah hitung mundur sudah pernah berjalan / sedang dijeda
  /// (`remaining < duration`).
  bool get hasStarted => _remaining < _duration;

  /// Apakah hitung mundur sedang berhenti di tengah sesi
  /// (`!isRunning && hasStarted && remaining > 0`).
  bool get isPaused =>
      !_isRunning && hasStarted && _remaining > Duration.zero;

  /// Apakah sisa waktu sesi sudah habis (`remaining == 0`).
  bool get isFinished => _remaining <= Duration.zero;

  /// Apakah sesi bisa dihentikan (sedang berjalan atau dijeda).
  bool get canStop => _isRunning || isPaused;

  /// Durasi yang sudah berjalan pada sesi saat ini.
  Duration get elapsed {
    final currentRemaining = _isRunning ? _remainingFromEndsAt() : _remaining;
    final elapsed = _duration - currentRemaining;
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  /// Porsi waktu sesi yang sudah terpakai, dijepit pada rentang 0..1.
  double get progress {
    final total = _duration.inMicroseconds;
    if (total <= 0) return 0;
    final used = total - _remaining.inMicroseconds;
    if (used <= 0) return 0;
    if (used >= total) return 1;
    return used / total;
  }

  /// Dipanggil TEPAT SEKALI saat hitung mundur habis secara alami.
  ///
  /// Provider tidak akan meledak bila handler melempar error: error ditelan
  /// (hanya dicatat lewat [debugPrint]) supaya kegagalan Firestore tidak
  /// membuat aplikasi crash.
  PomodoroCompletionHandler? onCompleted;

  /// Ubah durasi timer sesuai keinginan pengguna.
  ///
  /// [duration] dijepit ke rentang [minDuration]..[maxDuration]. Perubahan
  /// diabaikan (return `false`) saat hitung mundur sedang berjalan. Bila
  /// berhasil, sisa waktu di-reset ke durasi baru.
  bool setDuration(Duration duration) {
    if (_disposed || _isRunning) return false;

    final clamped = _clampDuration(duration);
    if (clamped == _duration) return false;

    _duration = clamped;
    _savedDuration = clamped;
    _remaining = _duration;
    _endsAt = null;
    _startedAt = null;
    _notify();
    return true;
  }

  /// Mulai / lanjutkan hitung mundur.
  void start() {
    if (_disposed || _isRunning || isFinished) return;

    final now = DateTime.now();
    _endsAt = now.add(_remaining);
    // Waktu mulai sesi; pause/lanjutkan tidak mengubahnya supaya `startedAt`
    // pada payload penyimpanan tetap waktu mulai sesi.
    _startedAt ??= now;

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
      // tertunda); selesaikan sesi sekarang agar tidak tersangkut di 00:00.
      _finishSession();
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
  /// Bila sudah ada waktu berjalan, mengembalikan [PomodoroCompletion] berisi
  /// durasi parsial agar bisa disimpan ke riwayat. Setelah itu timer kembali
  /// ke durasi penuh dan siap dipakai lagi.
  PomodoroCompletion? stop() {
    if (_disposed) return null;

    final now = DateTime.now();
    final currentRemaining = _isRunning ? _remainingFromEndsAt() : _remaining;
    final elapsed = _duration - currentRemaining;
    final safeElapsed = elapsed.isNegative ? Duration.zero : elapsed;

    PomodoroCompletion? completion;
    if (safeElapsed > Duration.zero) {
      completion = PomodoroCompletion(
        startedAt: _startedAt ?? now.subtract(safeElapsed),
        completedAt: now,
        duration: safeElapsed,
      );
    }

    _ticker?.cancel();
    _ticker = null;
    _isRunning = false;
    _endsAt = null;
    _startedAt = null;
    _remaining = _duration;
    _notify();
    return completion;
  }

  /// Hentikan hitung mundur dan kembalikan sesi ke durasi penuh.
  void reset() {
    if (_disposed) return;

    _ticker?.cancel();
    _ticker = null;
    _isRunning = false;
    _endsAt = null;
    _remaining = _duration;
    _startedAt = null;
    _notify();
  }

  /// Hanya untuk test: selesaikan sesi secara alami tanpa menunggu hitung
  /// mundur benar-benar habis.
  void completeSessionForTest() {
    if (_disposed) return;
    _finishSession();
  }

  /// Hanya untuk test: kembalikan durasi pilihan tersimpan ke nilai default.
  static void resetSavedDurationForTest() {
    _savedDuration = defaultDuration;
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
    if (difference > _duration) return _duration;
    return difference;
  }

  /// Ticker 1 detik: hitung sisa waktu dari wall clock lalu minta repaint.
  void _onTick() {
    if (_disposed || !_isRunning) return;

    final remaining = _remainingFromEndsAt();
    if (remaining <= Duration.zero) {
      _finishSession();
      return;
    }
    _remaining = remaining;
    _notify();
  }

  /// Akhiri sesi secara alami: panggil [onCompleted] tepat sekali lalu
  /// kembalikan timer ke durasi penuh (tidak auto-start).
  void _finishSession() {
    _ticker?.cancel();
    _ticker = null;
    _isRunning = false;
    _remaining = Duration.zero;
    _endsAt = null;

    final now = DateTime.now();
    final completion = PomodoroCompletion(
      startedAt: _startedAt ?? now.subtract(_duration),
      completedAt: now,
      duration: _duration,
    );

    _remaining = _duration;
    _startedAt = null;
    _notify();
    _notifyCompleted(completion);
  }

  /// Panggil handler dengan proteksi error (tidak pernah dilempar ke UI).
  void _notifyCompleted(PomodoroCompletion completion) {
    final handler = onCompleted;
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
      debugPrint('PomodoroProvider.onCompleted gagal: $error');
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
    onCompleted = null;
    super.dispose();
  }
}
