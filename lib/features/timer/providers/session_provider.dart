import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/session_model.dart';

/// Riwayat sesi belajar (users/{uid}/sessions) + penyimpanan sesi fokus
/// yang diselesaikan oleh timer hitung mundur.
class SessionProvider extends ChangeNotifier {
  SessionProvider({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  List<SessionModel> _sessions = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  bool _disposed = false;

  /// Daftar sesi terbaru lebih dulu (diisi dari stream Firestore).
  List<SessionModel> get sessions => List.unmodifiable(_sessions);

  CollectionReference<Map<String, dynamic>> _sessionsRef(String uid) =>
      _firestore
          .collection(AppConstants.usersCollection)
          .doc(uid)
          .collection(AppConstants.sessionsCollection);

  void _notifySafely() {
    if (_disposed) return;
    notifyListeners();
  }

  /// Mulai mendengarkan riwayat sesi user yang sedang login.
  ///
  /// Idempoten: pemanggilan berulang tidak membuat subscription baru.
  void startListening() {
    if (_disposed || _subscription != null) return;
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    final snapshots = _sessionsRef(uid)
        .orderBy('date', descending: true)
        .snapshots();
    _subscription = snapshots.listen(
      (snapshot) {
        if (_disposed) return;
        _sessions = snapshot.docs.map(SessionModel.fromFirestore).toList();
        notifyListeners();
      },
      onError: (Object error) {
        debugPrint('SessionProvider.startListening error: $error');
      },
    );
  }

  /// Simpan satu sesi fokus yang baru selesai ke users/{uid}/sessions.
  ///
  /// Dokumen memakai id otomatis (`doc()`), lalu field-nya mengikuti
  /// [SessionModel.toMap]. Mengembalikan id dokumen baru, atau `null` bila
  /// belum login / gagal. Tidak pernah melempar error ke UI.
  Future<String?> recordCompletedFocus({
    required DateTime startedAt,
    required DateTime completedAt,
    required int durationMinutes,
    int? durationSeconds,
    String taskId = '',
    String title = AppConstants.defaultSessionTitle,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;

    final cleanTitle = title.trim();
    final resolvedTitle =
        cleanTitle.isEmpty ? AppConstants.defaultSessionTitle : cleanTitle;

    final rawSeconds =
        durationSeconds ?? completedAt.difference(startedAt).inSeconds;
    final resolvedSeconds = rawSeconds < 0 ? 0 : rawSeconds;

    // Hindari durasi 0 menit di statistik bila fokus benar-benar berjalan.
    var resolvedMinutes = durationMinutes < 0 ? 0 : durationMinutes;
    if (resolvedSeconds > 0 && resolvedMinutes < 1) {
      resolvedMinutes = 1;
    }

    final docRef = _sessionsRef(uid).doc();
    final session = SessionModel(
      id: docRef.id,
      title: resolvedTitle,
      startTime: startedAt,
      date: completedAt,
      durationSeconds: resolvedSeconds,
      durationMinutes: resolvedMinutes,
      taskId: taskId,
    );

    try {
      await docRef.set(session.toMap());
      return docRef.id;
    } catch (error) {
      debugPrint('SessionProvider.recordCompletedFocus gagal: $error');
      return null;
    }
  }

  /// Ubah judul sesi (mis. nama mata pelajaran) setelah disimpan.
  Future<void> renameSession(String sessionId, String title) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    final clean = title.trim();
    await _sessionsRef(uid).doc(sessionId).update({
      'title': clean.isEmpty ? AppConstants.defaultSessionTitle : clean,
    });
  }

  Future<void> deleteSession(String sessionId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await _sessionsRef(uid).doc(sessionId).delete();
  }

  /// Dipanggil saat Logout: kosongkan data & hentikan stream/listener.
  void clear() {
    _subscription?.cancel();
    _subscription = null;
    _sessions = [];
    _notifySafely();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }
}
