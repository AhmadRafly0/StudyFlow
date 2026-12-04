import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../models/note_model.dart';

class NoteProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  NoteProvider({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  List<NoteModel> _notes = [];
  List<NoteModel> get notes => List.unmodifiable(_notes);

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _notesSubscription;

  int _listenerGeneration = 0;

  CollectionReference<Map<String, dynamic>> _notesCollection(String uid) {
    return _firestore.collection('users').doc(uid).collection('notes');
  }

  String _requireUserId() {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Silakan login terlebih dahulu.');
    }

    return user.uid;
  }

  // Mengambil dan memantau catatan pengguna.
  void listenToNotes() {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      _notesSubscription?.cancel();
      _notesSubscription = null;
      _notes = [];
      _isLoading = false;
      _errorMessage = 'Silakan login terlebih dahulu.';
      notifyListeners();
      return;
    }

    final generation = ++_listenerGeneration;

    _notesSubscription?.cancel();
    _notes = [];
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    _notesSubscription = _notesCollection(uid).snapshots().listen(
      (snapshot) {
        if (generation != _listenerGeneration) return;

        _notes =
            snapshot.docs.map((doc) => NoteModel.fromFirestore(doc)).toList()
              ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

        _isLoading = false;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (error) {
        if (generation != _listenerGeneration) return;

        _isLoading = false;
        _errorMessage = 'Gagal mengambil data catatan: $error';
        notifyListeners();
      },
    );
  }

  // Menambahkan catatan baru.
  Future<void> addNote({
    required String title,
    required String content,
    required String subject,
  }) async {
    final uid = _requireUserId();
    final now = DateTime.now();

    final docRef = _notesCollection(uid).doc();

    final note = NoteModel(
      id: docRef.id,
      title: title.trim(),
      content: content.trim(),
      subject: subject.trim(),
      createdAt: now,
      updatedAt: now,
    );

    await docRef.set(note.toMap());
  }

  // Memperbarui catatan.
  Future<void> updateNote(NoteModel note) async {
    final uid = _requireUserId();

    final updatedNote = note.copyWith(updatedAt: DateTime.now());

    await _notesCollection(uid).doc(note.id).update(updatedNote.toMap());
  }

  // Menghapus catatan.
  Future<void> deleteNote(String noteId) async {
    final uid = _requireUserId();

    await _notesCollection(uid).doc(noteId).delete();
  }

  // Membersihkan data ketika pengguna logout.
  void clear() {
    _listenerGeneration++;

    _notesSubscription?.cancel();
    _notesSubscription = null;

    _notes = [];
    _isLoading = false;
    _errorMessage = null;

    notifyListeners();
  }

  @override
  void dispose() {
    _listenerGeneration++;
    _notesSubscription?.cancel();
    super.dispose();
  }
}
