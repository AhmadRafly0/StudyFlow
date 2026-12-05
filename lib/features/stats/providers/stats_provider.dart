import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/session_model.dart';
import '../../../models/task_model.dart';
import '../models/stats_summary.dart';
import '../utils/stats_utils.dart';

/// Sumber data read-only untuk halaman statistik.
///
/// Abstraksi ini membuat [StatsProvider] dapat diuji tanpa Firebase
/// (mis. dengan stream tiruan di unit test).
abstract class StatsDataSource {
  /// Stream seluruh sesi belajar milik user yang sedang login.
  Stream<List<SessionModel>> watchSessions();

  /// Stream seluruh tugas milik user yang sedang login.
  Stream<List<TaskModel>> watchTasks();
}

/// Implementasi [StatsDataSource] berbasis Firestore.
///
/// Query sengaja hanya memakai `orderBy` tanpa `where` agar tidak membutuhkan
/// composite index tambahan pada Firestore.
class FirestoreStatsDataSource implements StatsDataSource {
  FirestoreStatsDataSource({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> _collection(
    String uid,
    String name,
  ) {
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection(name);
  }

  @override
  Stream<List<SessionModel>> watchSessions() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const Stream<List<SessionModel>>.empty();
    return _collection(uid, AppConstants.sessionsCollection)
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(SessionModel.fromFirestore)
              .toList(growable: false),
        );
  }

  @override
  Stream<List<TaskModel>> watchTasks() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const Stream<List<TaskModel>>.empty();
    return _collection(uid, AppConstants.tasksCollection)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(TaskModel.fromFirestore)
              .toList(growable: false),
        );
  }
}

/// Provider statistik belajar 7 hari terakhir.
///
/// Menggabungkan dua stream data ([StatsDataSource.watchSessions] dan
/// [StatsDataSource.watchTasks]) lalu menghitung ulang ringkasan setiap kali
/// salah satu stream mengirim data. Provider ini tidak pernah melempar error
/// ke UI: kegagalan stream hanya mengisi [errorMessage].
class StatsProvider extends ChangeNotifier {
  StatsProvider({StatsDataSource? dataSource, DateTime Function()? nowProvider})
    : _injectedDataSource = dataSource,
      _nowProvider = nowProvider ?? DateTime.now {
    _summary = StudyStatsSummary.empty(now: _nowProvider());
  }

  /// Pesan error stream sesi dalam Bahasa Indonesia.
  static const String _sessionsErrorMessage =
      'Gagal memuat riwayat sesi belajar. Periksa koneksi internet Anda '
      'lalu coba lagi.';

  /// Pesan error stream tugas dalam Bahasa Indonesia.
  static const String _tasksErrorMessage =
      'Gagal memuat daftar tugas. Periksa koneksi internet Anda lalu '
      'coba lagi.';

  final StatsDataSource? _injectedDataSource;
  final DateTime Function() _nowProvider;

  StatsDataSource? _resolvedDataSource;
  late StudyStatsSummary _summary;
  String? _errorMessage;
  bool _isLoading = true;
  bool _hasLoadedOnce = false;
  bool _sessionsSettled = false;
  bool _tasksSettled = false;
  bool _started = false;
  bool _disposed = false;

  List<SessionModel> _sessions = const <SessionModel>[];
  List<TaskModel> _tasks = const <TaskModel>[];
  StreamSubscription<List<SessionModel>>? _sessionSubscription;
  StreamSubscription<List<TaskModel>>? _taskSubscription;

  /// Sumber data dibuat lazy agar provider bisa dibuat sebelum Firebase
  /// diinisialisasi (mis. pada unit test yang menyuntikkan data source tiruan).
  StatsDataSource get _dataSource =>
      _resolvedDataSource ??= _injectedDataSource ?? FirestoreStatsDataSource();

  /// `true` selama data awal belum lengkap dan belum ada error.
  bool get isLoading => _isLoading;

  /// `true` bila data awal sudah pernah diterima.
  ///
  /// Bernilai `false` sebelum ada data pertama dari kedua stream dan sebelum
  /// error pertama. Dipakai UI untuk membedakan loading awal (skeleton) dengan
  /// pull-to-refresh (indikator refresh saja), sehingga tidak direset oleh
  /// [refresh].
  bool get hasLoadedOnce => _hasLoadedOnce;

  /// Pesan error siap tampil, atau `null` bila tidak ada error.
  String? get errorMessage => _errorMessage;

  /// Ringkasan statistik terbaru (selalu berisi 7 titik data harian).
  StudyStatsSummary get summary => _summary;

  /// Statistik harian 7 hari terakhir, kronologis (tertua -> hari ini).
  List<DailyStudyStat> get dailyStats =>
      List<DailyStudyStat>.unmodifiable(_summary.dailyStats);

  /// Daftar tugas terakhir dari stream (read-only).
  ///
  /// Dipakai seksi "History Tugas" pada layar Statistik.
  List<TaskModel> get tasks => List<TaskModel>.unmodifiable(_tasks);

  /// Mulai mendengarkan kedua stream data statistik.
  ///
  /// Idempoten: pemanggilan berulang tidak membuat subscription baru.
  void startListening() {
    if (_disposed || _started) return;
    _started = true;
    _subscribeToSessions();
    _subscribeToTasks();
  }

  /// Memuat ulang data statistik.
  ///
  /// Membatalkan stream lama, mereset error, menandai loading, lalu
  /// berlangganan kembali. Pembatalan tidak di-`await`: `cancel()` sudah
  /// melepaskan listener secara sinkron, dan menunggu Future-nya bisa
  /// menggantung pada zona waktu tiruan di widget test.
  Future<void> refresh() async {
    if (_disposed) return;

    _started = true;
    _isLoading = true;
    _errorMessage = null;
    _sessionsSettled = false;
    _tasksSettled = false;
    _notifySafely();

    _sessionSubscription?.cancel();
    _taskSubscription?.cancel();
    _sessionSubscription = null;
    _taskSubscription = null;
    if (_disposed) return;

    _subscribeToSessions();
    _subscribeToTasks();
  }

  /// Dipanggil saat Logout: kosongkan data dan hentikan stream/listener.
  void clear() {
    if (_disposed) return;
    _sessionSubscription?.cancel();
    _taskSubscription?.cancel();
    _sessionSubscription = null;
    _taskSubscription = null;
    _started = false;
    _sessions = const <SessionModel>[];
    _tasks = const <TaskModel>[];
    _summary = StudyStatsSummary.empty(now: _nowProvider());
    _errorMessage = null;
    _sessionsSettled = false;
    _tasksSettled = false;
    _isLoading = true;
    _hasLoadedOnce = false;
    _notifySafely();
  }

  void _subscribeToSessions() {
    try {
      _sessionSubscription = _dataSource.watchSessions().listen(
        _handleSessions,
        onError: (Object error) {
          debugPrint('StatsProvider.watchSessions error: $error');
          _handleStreamError(_sessionsErrorMessage, sessions: true);
        },
        onDone: () {
          if (_disposed) return;
          _sessionsSettled = true;
          _recompute();
        },
      );
    } catch (error) {
      debugPrint('StatsProvider.watchSessions gagal berlangganan: $error');
      _handleStreamError(_sessionsErrorMessage, sessions: true);
    }
  }

  void _subscribeToTasks() {
    try {
      _taskSubscription = _dataSource.watchTasks().listen(
        _handleTasks,
        onError: (Object error) {
          debugPrint('StatsProvider.watchTasks error: $error');
          _handleStreamError(_tasksErrorMessage, sessions: false);
        },
        onDone: () {
          if (_disposed) return;
          _tasksSettled = true;
          _recompute();
        },
      );
    } catch (error) {
      debugPrint('StatsProvider.watchTasks gagal berlangganan: $error');
      _handleStreamError(_tasksErrorMessage, sessions: false);
    }
  }

  void _handleSessions(List<SessionModel> sessions) {
    if (_disposed) return;
    _sessions = List<SessionModel>.unmodifiable(sessions);
    _sessionsSettled = true;
    _recompute();
  }

  void _handleTasks(List<TaskModel> tasks) {
    if (_disposed) return;
    _tasks = List<TaskModel>.unmodifiable(tasks);
    _tasksSettled = true;
    _recompute();
  }

  /// Menandai satu stream gagal, menyiapkan pesan error, dan menghentikan
  /// indikator loading (sesuai perilaku wajib provider).
  void _handleStreamError(String message, {required bool sessions}) {
    if (_disposed) return;
    if (sessions) {
      _sessionsSettled = true;
    } else {
      _tasksSettled = true;
    }
    _errorMessage = message;
    _isLoading = false;
    _hasLoadedOnce = true;
    _notifySafely();
  }

  /// Menghitung ulang ringkasan dari data yang terakhir diterima.
  void _recompute() {
    if (_disposed) return;
    _summary = buildStudyStatsSummary(
      sessions: _sessions,
      tasks: _tasks,
      now: _nowProvider(),
    );
    if (_sessionsSettled && _tasksSettled) {
      _isLoading = false;
      _hasLoadedOnce = true;
    }
    _notifySafely();
  }

  void _notifySafely() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sessionSubscription?.cancel();
    _taskSubscription?.cancel();
    _sessionSubscription = null;
    _taskSubscription = null;
    super.dispose();
  }
}
