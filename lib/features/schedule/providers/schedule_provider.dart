import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/schedule_model.dart';

class ScheduleProvider extends ChangeNotifier {
  ScheduleProvider({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  // Menyimpan seluruh jadwal pengguna.
  List<ScheduleModel> _schedules = [];

  // Status loading dan error.
  bool _isLoading = false;
  String? _errorMessage;

  // Listener untuk perubahan data Firestore.
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _scheduleSubscription;
  String? _listeningUid;
  bool _disposed = false;

  // Getter agar data bisa dibaca oleh UI.
  List<ScheduleModel> get schedules => List.unmodifiable(_schedules);

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  void _notifySafely() {
    if (_disposed) return;
    notifyListeners();
  }

  // Mendapatkan koleksi jadwal milik pengguna yang sedang login.
  CollectionReference<Map<String, dynamic>> _userSchedulesCollection() {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw StateError('Pengguna belum login.');
    }

    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection(AppConstants.schedulesCollection);
  }

  // Mengambil jadwal secara real-time dari Firestore.
  //
  // Idempoten untuk uid yang sama kecuali [force] bernilai true.
  Future<void> startListening({bool force = false}) async {
    if (_disposed) return;

    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      final previous = _scheduleSubscription;
      _scheduleSubscription = null;
      _listeningUid = null;
      if (previous != null) {
        await previous.cancel();
      }
      if (_disposed) return;
      _schedules = [];
      _isLoading = false;
      _errorMessage = 'Silakan login terlebih dahulu.';
      _notifySafely();
      return;
    }

    if (!force && _scheduleSubscription != null && _listeningUid == uid) {
      return;
    }

    final previous = _scheduleSubscription;
    _scheduleSubscription = null;
    _listeningUid = uid;
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    if (previous != null) {
      await previous.cancel();
      if (_disposed || _listeningUid != uid || _scheduleSubscription != null) {
        return;
      }
    }

    _scheduleSubscription =
        _userSchedulesCollection().snapshots().listen(
      (snapshot) {
        if (_disposed) return;
        _schedules = snapshot.docs
            .map((doc) => ScheduleModel.fromFirestore(doc))
            .toList();

        // Urutkan berdasarkan hari dan jam mulai.
        _schedules.sort((a, b) {
          final dayComparison = a.day.compareTo(b.day);

          if (dayComparison != 0) {
            return dayComparison;
          }

          return a.startTime.compareTo(b.startTime);
        });

        _isLoading = false;
        _errorMessage = null;
        _notifySafely();
      },
      onError: (Object error) {
        if (_disposed) return;
        _scheduleSubscription = null;
        _listeningUid = null;
        _isLoading = false;
        _errorMessage = 'Gagal mengambil data jadwal: $error';
        _notifySafely();
      },
      cancelOnError: true,
    );
  }

  // Mengambil jadwal berdasarkan hari.
  List<ScheduleModel> getSchedulesByDay(int day) {
    return _schedules
        .where((schedule) => schedule.day == day)
        .toList();
  }

  // Menambahkan jadwal baru.
  Future<void> addSchedule(ScheduleModel schedule) async {
    try {
      _errorMessage = null;

      final docRef = _userSchedulesCollection().doc();

      final newSchedule = schedule.copyWith(
        id: docRef.id,
      );

      await docRef.set(newSchedule.toMap());
    } catch (error) {
      _errorMessage = 'Gagal menambahkan jadwal: $error';
      _notifySafely();
      rethrow;
    }
  }

  // Mengubah jadwal yang sudah ada.
  Future<void> updateSchedule(ScheduleModel schedule) async {
    try {
      _errorMessage = null;

      if (schedule.id.isEmpty) {
        throw ArgumentError('ID jadwal tidak boleh kosong.');
      }

      await _userSchedulesCollection()
          .doc(schedule.id)
          .update(schedule.toMap());
    } catch (error) {
      _errorMessage = 'Gagal memperbarui jadwal: $error';
      _notifySafely();
      rethrow;
    }
  }

  // Menghapus jadwal.
  Future<void> deleteSchedule(String scheduleId) async {
    try {
      _errorMessage = null;

      await _userSchedulesCollection()
          .doc(scheduleId)
          .delete();
    } catch (error) {
      _errorMessage = 'Gagal menghapus jadwal: $error';
      _notifySafely();
      rethrow;
    }
  }

  // Membersihkan data dan menghentikan listener saat logout.
  void clear() {
    _scheduleSubscription?.cancel();
    _scheduleSubscription = null;
    _listeningUid = null;

    _schedules = [];
    _isLoading = false;
    _errorMessage = null;

    _notifySafely();
  }

  @override
  void dispose() {
    _disposed = true;
    _scheduleSubscription?.cancel();
    _scheduleSubscription = null;
    _listeningUid = null;
    super.dispose();
  }
}
