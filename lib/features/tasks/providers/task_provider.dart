import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/task_model.dart';

class TaskProvider extends ChangeNotifier {
  TaskProvider({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    @visibleForTesting this._watchRawTasks,
  }) : _firestoreOverride = firestore,
       _authOverride = auth;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;
  final Stream<List<TaskModel>> Function(String uid)? _watchRawTasks;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  String? _streamUserId;
  Stream<List<TaskModel>>? _tasksStream;
  StreamSubscription<List<TaskModel>>? _firestoreSubscription;
  StreamController<List<TaskModel>>? _broadcastController;
  List<TaskModel>? _latestTasks;
  Object? _latestError;
  StackTrace? _latestErrorStackTrace;
  bool _hasLatestSnapshot = false;
  bool _disposed = false;

  Stream<List<TaskModel>> tasksFor(String uid) {
    if (uid.isEmpty) {
      throw ArgumentError.value(uid, 'uid', 'UID tidak boleh kosong');
    }
    if (_disposed) {
      return const Stream<List<TaskModel>>.empty();
    }

    if (_streamUserId != uid) {
      _resetStreamState();
      _streamUserId = uid;
    }

    if (_broadcastController == null || _broadcastController!.isClosed) {
      late final StreamController<List<TaskModel>> controller;
      controller = StreamController<List<TaskModel>>.broadcast(
        onCancel: () {
          // Tunda ke microtask agar transisi StreamBuilder (unsubscribe stream
          // lama lalu langsung subscribe stream baru saat refresh()) tidak
          // dianggap sebagai unmount permanen.
          scheduleMicrotask(() {
            if (_disposed ||
                !identical(_broadcastController, controller) ||
                controller.hasListener) {
              return;
            }
            _resetStreamState();
          });
        },
      );
      _broadcastController = controller;
    }

    _ensureFirestoreSubscription(uid);

    return _tasksStream ??= _createReplayStream();
  }

  Stream<List<TaskModel>> _defaultWatchRawTasks(String uid) {
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection(AppConstants.tasksCollection)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => TaskModel.fromFirestore(doc))
              .toList(growable: false),
        );
  }

  void _ensureFirestoreSubscription(String uid) {
    if (_disposed || _firestoreSubscription != null || _latestError != null) {
      return;
    }
    final controller = _broadcastController;
    if (controller == null || controller.isClosed) return;

    final rawStream = (_watchRawTasks ?? _defaultWatchRawTasks)(uid);
    _firestoreSubscription = rawStream.listen(
      (rawTasks) {
        if (_disposed || _streamUserId != uid || controller.isClosed) {
          return;
        }
        final tasks = List<TaskModel>.of(rawTasks)
          ..sort((a, b) => a.deadline.compareTo(b.deadline));
        final immutableTasks = List<TaskModel>.unmodifiable(tasks);
        _latestTasks = immutableTasks;
        _latestError = null;
        _latestErrorStackTrace = null;
        _hasLatestSnapshot = true;
        controller.add(immutableTasks);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (_disposed || _streamUserId != uid || controller.isClosed) {
          return;
        }
        _firestoreSubscription = null;
        _latestTasks = null;
        _latestError = error;
        _latestErrorStackTrace = stackTrace;
        _hasLatestSnapshot = false;
        controller.addError(error, stackTrace);
      },
      cancelOnError: true,
    );
  }

  Stream<List<TaskModel>> _createReplayStream() {
    final targetUid = _streamUserId;
    final controller = _broadcastController;
    if (controller == null || controller.isClosed || targetUid == null) {
      return const Stream<List<TaskModel>>.empty();
    }

    return Stream<List<TaskModel>>.multi((subscriber) {
      if (_disposed || controller.isClosed || _streamUserId != targetUid) {
        subscriber.close();
        return;
      }

      if (_hasLatestSnapshot && _latestTasks != null) {
        subscriber.add(_latestTasks!);
      } else if (_latestError != null) {
        subscriber.addError(_latestError!, _latestErrorStackTrace);
      }

      final subscription = controller.stream.listen(
        subscriber.add,
        onError: subscriber.addError,
        onDone: subscriber.close,
      );
      subscriber.onCancel = subscription.cancel;
    }, isBroadcast: true);
  }

  void _resetStreamState() {
    _firestoreSubscription?.cancel();
    _firestoreSubscription = null;
    final controller = _broadcastController;
    _broadcastController = null;
    if (controller != null && !controller.isClosed) {
      controller.close();
    }
    _streamUserId = null;
    _tasksStream = null;
    _latestTasks = null;
    _latestError = null;
    _latestErrorStackTrace = null;
    _hasLatestSnapshot = false;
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
    if (_disposed) return;
    _firestoreSubscription?.cancel();
    _firestoreSubscription = null;
    _tasksStream = null;
    _latestTasks = null;
    _latestError = null;
    _latestErrorStackTrace = null;
    _hasLatestSnapshot = false;
    if (_streamUserId != null &&
        _broadcastController != null &&
        !_broadcastController!.isClosed &&
        _broadcastController!.hasListener) {
      _ensureFirestoreSubscription(_streamUserId!);
    }
    notifyListeners();
  }

  /// Dipanggil saat Logout: hentikan penggunaan stream/listener tugas.
  void clear() {
    if (_disposed) return;
    _resetStreamState();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _resetStreamState();
    super.dispose();
  }
}
