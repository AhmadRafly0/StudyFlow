import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/task_model.dart';

class TaskProvider extends ChangeNotifier {
  TaskProvider({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  String? _streamUserId;
  Stream<List<TaskModel>>? _tasksStream;

  Stream<List<TaskModel>> tasksFor(String uid) {
    if (uid.isEmpty) {
      throw ArgumentError.value(uid, 'uid', 'UID tidak boleh kosong');
    }

    if (_streamUserId == uid && _tasksStream != null) {
      return _tasksStream!;
    }

    _streamUserId = uid;
    _tasksStream = _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection(AppConstants.tasksCollection)
        .snapshots()
        .map((snapshot) {
          final tasks =
              snapshot.docs.map((doc) => TaskModel.fromFirestore(doc)).toList()
                ..sort((a, b) => a.deadline.compareTo(b.deadline));
          return tasks;
        });
    return _tasksStream!;
  }

  Future<void> addTask({
    required String uid,
    required String title,
    required String subject,
    required DateTime deadline,
    required String priority,
  }) async {
    final task = TaskModel(
      id: '',
      title: title.trim(),
      subject: subject.trim(),
      deadline: deadline,
      priority: priority,
      createdAt: DateTime.now(),
    );
    final data = task.toMap()..['createdAt'] = FieldValue.serverTimestamp();
    await _userTasks(uid).add(data);
  }

  Future<void> updateTask({
    required String uid,
    required TaskModel task,
  }) async {
    await _userTasks(uid).doc(task.id).update(task.toMap());
  }

  Future<void> setTaskDone({
    required String uid,
    required String taskId,
    required bool isDone,
  }) async {
    await _userTasks(uid).doc(taskId).update({'isDone': isDone});
  }

  Future<void> deleteTask({required String uid, required String taskId}) async {
    await _userTasks(uid).doc(taskId).delete();
  }

  CollectionReference<Map<String, dynamic>> _userTasks(String uid) {
    if (uid.isEmpty || uid != _auth.currentUser?.uid) {
      throw StateError('Pengguna tidak valid untuk mengubah tugas.');
    }
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection(AppConstants.tasksCollection);
  }

  void refresh() {
    _streamUserId = null;
    _tasksStream = null;
    notifyListeners();
  }

  /// Dipanggil saat Logout: hentikan penggunaan stream/listener tugas.
  void clear() {
    _streamUserId = null;
    _tasksStream = null;
    notifyListeners();
  }
}
