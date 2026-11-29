import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/app_constants.dart';

/// Dokumen: users/{uid}/sessions/{sessionId}
class SessionModel {
  final String id;

  /// Judul sesi (mis. nama mata pelajaran). Default 'Untitled' saat Stop,
  /// lalu bisa diubah lewat riwayat.
  final String title;

  /// Waktu tombol Start ditekan (disimpan sebagai Timestamp).
  final DateTime startTime;

  /// Waktu sesi belajar selesai (tombol Stop ditekan).
  final DateTime date;

  /// Durasi aktual dalam detik (date - startTime) — presisi penuh.
  final int durationSeconds;

  /// Durasi fokus dalam menit utuh (untuk statistik/chart).
  final int durationMinutes;

  /// ID tugas yang dikerjakan. Boleh kosong ("").
  final String taskId;

  const SessionModel({
    required this.id,
    required this.date,
    required this.durationMinutes,
    this.title = AppConstants.defaultSessionTitle,
    DateTime? startTime,
    int? durationSeconds,
    this.taskId = '',
  })  : startTime = startTime ?? date,
        durationSeconds = durationSeconds ?? durationMinutes * 60;

  factory SessionModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    final date = (data['date'] as Timestamp?)?.toDate() ?? DateTime.now();
    final durationMinutes = (data['durationMinutes'] as num?)?.toInt() ?? 0;
    return SessionModel(
      id: doc.id,
      title: data['title'] as String? ?? AppConstants.defaultSessionTitle,
      startTime: (data['startTime'] as Timestamp?)?.toDate() ?? date,
      date: date,
      durationSeconds:
          (data['durationSeconds'] as num?)?.toInt() ?? durationMinutes * 60,
      durationMinutes: durationMinutes,
      taskId: data['taskId'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'startTime': Timestamp.fromDate(startTime),
      'date': Timestamp.fromDate(date),
      'durationSeconds': durationSeconds,
      'durationMinutes': durationMinutes,
      'taskId': taskId,
    };
  }

  SessionModel copyWith({
    String? id,
    String? title,
    DateTime? startTime,
    DateTime? date,
    int? durationSeconds,
    int? durationMinutes,
    String? taskId,
  }) {
    return SessionModel(
      id: id ?? this.id,
      title: title ?? this.title,
      startTime: startTime ?? this.startTime,
      date: date ?? this.date,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      taskId: taskId ?? this.taskId,
    );
  }
}
