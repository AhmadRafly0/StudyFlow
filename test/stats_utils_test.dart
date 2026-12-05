import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/features/stats/models/stats_summary.dart';
import 'package:studyflow/features/stats/utils/stats_utils.dart';
import 'package:studyflow/models/session_model.dart';
import 'package:studyflow/models/task_model.dart';

/// Waktu acuan tetap agar test tidak bergantung pada jam mesin.
///
/// Dipilih pukul 23:55 agar sesi pada hari yang sama tetap dihitung benar.
final DateTime _now = DateTime(2026, 11, 29, 23, 55);

/// Sesi belajar ringkas dengan durasi dalam menit.
SessionModel _session(DateTime date, int minutes, {String id = 's'}) =>
    SessionModel(id: id, date: date, durationMinutes: minutes);

/// Tugas ringkas; hanya [isDone] yang relevan untuk statistik.
TaskModel _task(String id, {bool isDone = false}) => TaskModel(
  id: id,
  title: 'Tugas $id',
  subject: 'Umum',
  deadline: DateTime(2026, 11, 30),
  isDone: isDone,
  createdAt: DateTime(2026, 11, 1),
);

/// Ringkasan buatan langsung untuk menguji getter tanpa data mentah.
StudyStatsSummary _summary({
  Duration totalDuration = Duration.zero,
  int totalSessions = 0,
  int completedTasks = 0,
  int totalTasks = 0,
}) => StudyStatsSummary(
  totalDuration: totalDuration,
  totalSessions: totalSessions,
  completedTasks: completedTasks,
  totalTasks: totalTasks,
  dailyStats: const <DailyStudyStat>[],
);

void main() {
  group('buildDailyStudyStats', () {
    test('data kosong menghasilkan 7 hari nol secara kronologis', () {
      final result = buildDailyStudyStats(const <SessionModel>[], now: _now);

      expect(result, hasLength(StudyStatsSummary.dayCount));
      expect(result, hasLength(7));
      for (var index = 0; index < result.length; index++) {
        // 23 Nov 2026 .. 29 Nov 2026 (hari tertua -> hari ini).
        expect(
          isSameLocalDay(result[index].date, DateTime(2026, 11, 23 + index)),
          isTrue,
          reason: 'tanggal pada indeks $index tidak sesuai urutan',
        );
        expect(result[index].durationMinutes, 0);
        expect(result[index].sessionCount, 0);
      }
      expect(isSameLocalDay(result.last.date, _now), isTrue);
    });

    test('sesi di luar rentang 7 hari diabaikan', () {
      final sessions = <SessionModel>[
        // Tujuh hari sebelum hari ini: di luar jendela 7 hari.
        _session(DateTime(2026, 11, 22, 10), 60, id: 'luar-7'),
        // Jauh di masa lalu.
        _session(DateTime(2026, 10, 30, 9), 30, id: 'luar-lama'),
        // Tanggal masa depan juga diabaikan.
        _session(DateTime(2026, 11, 30, 8), 15, id: 'masa-depan'),
        // Satu-satunya sesi yang sah (25 Nov 2026, indeks 2).
        _session(DateTime(2026, 11, 25, 19), 20, id: 'dalam'),
      ];

      final result = buildDailyStudyStats(sessions, now: _now);
      final totalMinutes = result.fold<int>(
        0,
        (sum, day) => sum + day.durationMinutes,
      );
      final totalSessions = result.fold<int>(
        0,
        (sum, day) => sum + day.sessionCount,
      );

      expect(totalMinutes, 20);
      expect(totalSessions, 1);
      expect(result[2].durationMinutes, 20);
      expect(result[2].sessionCount, 1);
    });

    test('beberapa sesi pada hari yang sama dijumlahkan', () {
      final sessions = <SessionModel>[
        _session(DateTime(2026, 11, 29, 8), 25, id: 'pagi'),
        _session(DateTime(2026, 11, 29, 20), 30, id: 'malam'),
        _session(DateTime(2026, 11, 27, 9), 10, id: 'dua-hari-lalu'),
      ];

      final result = buildDailyStudyStats(sessions, now: _now);

      // Hari ini: 25 + 30 menit dan dua sesi.
      expect(result.last.durationMinutes, 55);
      expect(result.last.sessionCount, 2);
      // 27 Nov 2026 berada pada indeks 4.
      expect(result[4].durationMinutes, 10);
      expect(result[4].sessionCount, 1);
    });

    test('batas hari ke-7: hari ke-6 dihitung, hari ke-7 diabaikan', () {
      final sessions = <SessionModel>[
        // 23 Nov 2026 = 6 hari sebelum 29 Nov 2026 -> masih dihitung.
        _session(DateTime(2026, 11, 23, 0, 0), 5, id: 'hari-ke-6'),
        // 22 Nov 2026 = 7 hari sebelum 29 Nov 2026 -> diabaikan.
        _session(DateTime(2026, 11, 22, 23, 59), 7, id: 'hari-ke-7'),
      ];

      final result = buildDailyStudyStats(sessions, now: _now);

      expect(isSameLocalDay(result.first.date, DateTime(2026, 11, 23)), isTrue);
      expect(result.first.durationMinutes, 5);
      expect(result.first.sessionCount, 1);
      expect(
        result.fold<int>(0, (sum, day) => sum + day.durationMinutes),
        5,
        reason: 'sesi 22 Nov 2026 seharusnya tidak masuk jendela 7 hari',
      );
    });

    test('transisi lintas bulan dihitung benar', () {
      // Hari ini 1 Nov 2026; jendela mundur sampai 26 Okt 2026.
      final awalBulan = DateTime(2026, 11, 1, 8);
      final sessions = <SessionModel>[
        _session(DateTime(2026, 10, 31, 21), 40, id: 'okt-31'),
        _session(DateTime(2026, 10, 26, 7), 20, id: 'okt-26'),
        // 25 Okt 2026 = 7 hari sebelum 1 Nov 2026 -> diabaikan.
        _session(DateTime(2026, 10, 25, 12), 99, id: 'okt-25'),
      ];

      final result = buildDailyStudyStats(sessions, now: awalBulan);

      expect(result, hasLength(7));
      expect(isSameLocalDay(result.first.date, DateTime(2026, 10, 26)), isTrue);
      expect(isSameLocalDay(result.last.date, awalBulan), isTrue);
      expect(result[0].durationMinutes, 20); // 26 Okt
      expect(result[5].durationMinutes, 40); // 31 Okt
      expect(result.fold<int>(0, (sum, day) => sum + day.durationMinutes), 60);
      expect(result.fold<int>(0, (sum, day) => sum + day.sessionCount), 2);
    });

    test('transisi lintas tahun dihitung benar', () {
      // Hari ini 2 Jan 2027; jendela mundur sampai 27 Des 2026.
      final awalTahun = DateTime(2027, 1, 2, 9);
      final sessions = <SessionModel>[
        _session(DateTime(2026, 12, 31, 22), 45, id: 'akhir-tahun'),
        _session(DateTime(2027, 1, 1, 10), 15, id: 'tahun-baru'),
      ];

      final result = buildDailyStudyStats(sessions, now: awalTahun);

      expect(result, hasLength(7));
      expect(isSameLocalDay(result.first.date, DateTime(2026, 12, 27)), isTrue);
      expect(isSameLocalDay(result.last.date, awalTahun), isTrue);
      expect(result[4].durationMinutes, 45); // 31 Des 2026
      expect(result[5].durationMinutes, 15); // 1 Jan 2027
      expect(result[4].sessionCount, 1);
      expect(result[5].sessionCount, 1);
      expect(result.fold<int>(0, (sum, day) => sum + day.durationMinutes), 60);
    });
  });

  group('buildStudyStatsSummary', () {
    test('totalDuration dan totalSessions hanya dari 7 hari terakhir', () {
      final sessions = <SessionModel>[
        _session(DateTime(2026, 11, 29, 8), 25, id: 'a'),
        _session(DateTime(2026, 11, 29, 20), 30, id: 'b'),
        _session(DateTime(2026, 11, 27, 9), 10, id: 'c'),
        // Di luar jendela: tidak boleh menambah total.
        _session(DateTime(2026, 10, 1, 9), 99, id: 'd'),
      ];

      final summary = buildStudyStatsSummary(
        sessions: sessions,
        tasks: const <TaskModel>[],
        now: _now,
      );

      expect(summary.totalDuration, const Duration(minutes: 65));
      expect(summary.totalDuration.inMinutes, 65);
      expect(summary.totalSessions, 3);
      expect(summary.dailyStats, hasLength(7));
    });

    test('totalTasks dan completedTasks mengikuti TaskModel.isDone', () {
      final tasks = <TaskModel>[
        _task('t1', isDone: true),
        _task('t2', isDone: true),
        _task('t3'),
      ];

      final summary = buildStudyStatsSummary(
        sessions: const <SessionModel>[],
        tasks: tasks,
        now: _now,
      );

      expect(summary.totalTasks, 3);
      expect(summary.completedTasks, 2);
      expect(summary.completionPercentage, 67);
      expect(summary.hasTasks, isTrue);
    });

    test('completionPercentage 0 saat belum ada tugas', () {
      final summary = buildStudyStatsSummary(
        sessions: const <SessionModel>[],
        tasks: const <TaskModel>[],
        now: _now,
      );

      expect(summary.totalTasks, 0);
      expect(summary.completionPercentage, 0);
      expect(summary.hasTasks, isFalse);
    });

    test('completionPercentage 100 saat semua tugas selesai', () {
      final tasks = <TaskModel>[
        _task('t1', isDone: true),
        _task('t2', isDone: true),
        _task('t3', isDone: true),
      ];

      final summary = buildStudyStatsSummary(
        sessions: const <SessionModel>[],
        tasks: tasks,
        now: _now,
      );

      expect(summary.completionPercentage, 100);
    });

    test('completionPercentage dibulatkan ke bilangan bulat terdekat', () {
      // 2 dari 3 tugas = 66,67% -> 67%.
      final duaDariTiga = buildStudyStatsSummary(
        sessions: const <SessionModel>[],
        tasks: <TaskModel>[
          _task('t1', isDone: true),
          _task('t2', isDone: true),
          _task('t3'),
        ],
        now: _now,
      );
      expect(duaDariTiga.completionPercentage, 67);

      // 1 dari 6 tugas = 16,67% -> 17%.
      final satuDariEnam = buildStudyStatsSummary(
        sessions: const <SessionModel>[],
        tasks: <TaskModel>[
          _task('t1', isDone: true),
          _task('t2'),
          _task('t3'),
          _task('t4'),
          _task('t5'),
          _task('t6'),
        ],
        now: _now,
      );
      expect(satuDariEnam.completionPercentage, 17);

      // 5 dari 6 tugas = 83,33% -> 83%.
      final limaDariEnam = buildStudyStatsSummary(
        sessions: const <SessionModel>[],
        tasks: <TaskModel>[
          _task('t1', isDone: true),
          _task('t2', isDone: true),
          _task('t3', isDone: true),
          _task('t4', isDone: true),
          _task('t5', isDone: true),
          _task('t6'),
        ],
        now: _now,
      );
      expect(limaDariEnam.completionPercentage, 83);
    });

    test('completionPercentage dijepit pada rentang 0..100', () {
      // Data tidak konsisten: lebih banyak selesai daripada total.
      expect(
        _summary(completedTasks: 5, totalTasks: 3).completionPercentage,
        100,
      );
      // Nilai negatif tidak boleh bocor ke UI.
      expect(
        _summary(completedTasks: -2, totalTasks: 3).completionPercentage,
        0,
      );
      // Tidak ada tugas sama sekali.
      expect(
        _summary(completedTasks: 4, totalTasks: 0).completionPercentage,
        0,
      );
    });

    test('hasStudyData dan hasTasks mengikuti isi data', () {
      final kosong = buildStudyStatsSummary(
        sessions: const <SessionModel>[],
        tasks: const <TaskModel>[],
        now: _now,
      );
      expect(kosong.hasStudyData, isFalse);
      expect(kosong.hasTasks, isFalse);

      final adaSesi = buildStudyStatsSummary(
        sessions: <SessionModel>[_session(DateTime(2026, 11, 29, 10), 25)],
        tasks: const <TaskModel>[],
        now: _now,
      );
      expect(adaSesi.hasStudyData, isTrue);
      expect(adaSesi.hasTasks, isFalse);

      final hanyaTugas = buildStudyStatsSummary(
        sessions: const <SessionModel>[],
        tasks: <TaskModel>[_task('t1')],
        now: _now,
      );
      expect(hanyaTugas.hasStudyData, isFalse);
      expect(hanyaTugas.hasTasks, isTrue);

      // Getter juga benar saat durasi > 0 tetapi jumlah sesi 0 (data sintetis).
      expect(
        _summary(totalDuration: const Duration(minutes: 1)).hasStudyData,
        isTrue,
      );
      expect(_summary(totalSessions: 1).hasStudyData, isTrue);
    });
  });

  group('StudyStatsSummary.empty', () {
    test('menghasilkan 7 hari nol yang berakhir pada hari ini', () {
      // Lintas bulan: 1 Mar 2026 -> jendela mulai 23 Feb 2026.
      final summary = StudyStatsSummary.empty(now: DateTime(2026, 3, 1, 9, 30));

      expect(summary.totalDuration, Duration.zero);
      expect(summary.totalSessions, 0);
      expect(summary.totalTasks, 0);
      expect(summary.completedTasks, 0);
      expect(summary.completionPercentage, 0);
      expect(summary.hasStudyData, isFalse);
      expect(summary.hasTasks, isFalse);
      expect(summary.dailyStats, hasLength(7));
      expect(
        isSameLocalDay(summary.dailyStats.first.date, DateTime(2026, 2, 23)),
        isTrue,
      );
      expect(
        isSameLocalDay(summary.dailyStats.last.date, DateTime(2026, 3, 1)),
        isTrue,
      );
      for (final day in summary.dailyStats) {
        expect(day.durationMinutes, 0);
        expect(day.sessionCount, 0);
      }
    });
  });

  group('formatStudyDuration', () {
    test('durasi di bawah satu jam memakai satuan menit', () {
      expect(formatStudyDuration(Duration.zero), '0 mnt');
      expect(formatStudyDuration(const Duration(minutes: 45)), '45 mnt');
      expect(formatStudyDuration(const Duration(minutes: 59)), '59 mnt');
    });

    test('durasi kelipatan jam penuh tidak menampilkan menit', () {
      expect(formatStudyDuration(const Duration(minutes: 60)), '1 jam');
      expect(formatStudyDuration(const Duration(minutes: 120)), '2 jam');
    });

    test('durasi jam + menit ditampilkan lengkap', () {
      expect(formatStudyDuration(const Duration(minutes: 150)), '2 jam 30 mnt');
      expect(formatStudyDuration(const Duration(minutes: 61)), '1 jam 1 mnt');
    });

    test('detik diabaikan dan durasi negatif dianggap nol', () {
      // 59 detik belum genap satu menit.
      expect(formatStudyDuration(const Duration(seconds: 59)), '0 mnt');
      expect(formatStudyDuration(const Duration(minutes: -5)), '0 mnt');
    });
  });

  group('label hari dan tanggal', () {
    test('weekdayShortLabel memakai singkatan hari Indonesia', () {
      // 23 Nov 2026 (Senin) sampai 29 Nov 2026 (Minggu).
      const expected = <String>[
        'Sen',
        'Sel',
        'Rab',
        'Kam',
        'Jum',
        'Sab',
        'Min',
      ];
      for (var index = 0; index < expected.length; index++) {
        expect(
          weekdayShortLabel(DateTime(2026, 11, 23 + index)),
          expected[index],
        );
      }
    });

    test('formatShortDateId memakai nama bulan singkat', () {
      expect(formatShortDateId(DateTime(2026, 11, 29)), '29 Nov 2026');
      expect(formatShortDateId(DateTime(2026, 1, 5)), '5 Jan 2026');
      expect(formatShortDateId(DateTime(2026, 5, 1)), '1 Mei 2026');
    });

    test('formatLongDateId memakai nama bulan lengkap', () {
      expect(formatLongDateId(DateTime(2026, 11, 29)), '29 November 2026');
      expect(formatLongDateId(DateTime(2026, 8, 17)), '17 Agustus 2026');
      expect(formatLongDateId(DateTime(2026, 5, 12)), '12 Mei 2026');
    });

    test('formatChartTooltipDate menggabungkan hari dan tanggal singkat', () {
      expect(
        formatChartTooltipDate(DateTime(2026, 11, 29)),
        'Min, 29 Nov 2026',
      );
      expect(formatChartTooltipDate(DateTime(2026, 8, 17)), 'Sen, 17 Agu 2026');
    });

    test('isSameLocalDay hanya benar untuk tanggal lokal yang sama', () {
      expect(
        isSameLocalDay(
          DateTime(2026, 11, 29, 0, 0, 1),
          DateTime(2026, 11, 29, 23, 59, 59),
        ),
        isTrue,
      );
      expect(
        isSameLocalDay(DateTime(2026, 11, 29, 23), DateTime(2026, 11, 30)),
        isFalse,
      );
      expect(
        isSameLocalDay(DateTime(2025, 11, 29), DateTime(2026, 11, 29)),
        isFalse,
      );
      expect(
        isSameLocalDay(DateTime(2026, 10, 29), DateTime(2026, 11, 29)),
        isFalse,
      );
    });
  });

  group('UserProfileData', () {
    test('displayName memakai nama yang di-trim dan fallback Pengguna', () {
      expect(
        const UserProfileData(name: '  Faziz  ', email: '').displayName,
        'Faziz',
      );
      expect(
        const UserProfileData(name: '', email: 'faziz@example.com').displayName,
        'Pengguna',
      );
      expect(
        const UserProfileData(name: '   ', email: '').displayName,
        'Pengguna',
      );
    });

    test('initials diambil dari maksimal dua huruf awal nama', () {
      expect(const UserProfileData(name: 'Faziz', email: '').initials, 'F');
      expect(
        const UserProfileData(name: 'Faziz Ahmad', email: '').initials,
        'FA',
      );
      expect(
        const UserProfileData(name: 'faziz ahmad', email: '').initials,
        'FA',
      );
      // Hanya dua kata pertama yang dipakai.
      expect(const UserProfileData(name: 'A B C', email: '').initials, 'AB');
    });

    test('initials fallback ke huruf awal email bila nama kosong', () {
      expect(
        const UserProfileData(name: '', email: 'faziz@example.com').initials,
        'F',
      );
      expect(
        const UserProfileData(
          name: '  ',
          email: '  budi@example.com ',
        ).initials,
        'B',
      );
    });

    test('initials dan joinedAt punya nilai fallback yang aman', () {
      expect(const UserProfileData(name: '', email: '').initials, 'P');
      expect(const UserProfileData(name: '', email: '').joinedAt, isNull);

      final joinedAt = DateTime(2026, 5, 12);
      final profil = UserProfileData(
        name: 'Faziz',
        email: 'faziz@example.com',
        joinedAt: joinedAt,
      );
      expect(profil.joinedAt, joinedAt);
      expect(profil.displayName, 'Faziz');
      expect(profil.initials, 'F');
    });
  });

  group('total sepanjang waktu & format ringkas', () {
    test('buildStudyStatsSummary mengisi total semua sesi', () {
      final sessions = <SessionModel>[
        _session(DateTime(2026, 11, 29, 9), 25, id: 'a'),
        _session(DateTime(2026, 11, 28, 9), 30, id: 'b'),
        _session(DateTime(2026, 10, 1, 9), 120, id: 'c'),
      ];
      final tasks = <TaskModel>[
        TaskModel(
          id: 't1',
          title: 'A',
          subject: 'X',
          deadline: DateTime(2026, 12, 1),
          isDone: true,
          createdAt: DateTime(2026, 11, 1),
        ),
        TaskModel(
          id: 't2',
          title: 'B',
          subject: 'X',
          deadline: DateTime(2026, 12, 2),
          isDone: false,
          createdAt: DateTime(2026, 11, 2),
        ),
      ];

      final summary = buildStudyStatsSummary(
        sessions: sessions,
        tasks: tasks,
        now: _now,
      );

      // 7 hari terakhir: 25 + 30 = 55 menit; sepanjang waktu: + 120 = 175.
      expect(summary.totalDuration, const Duration(minutes: 55));
      expect(summary.totalSessions, 2);
      expect(summary.allTimeDuration, const Duration(minutes: 175));
      expect(summary.allTimeSessions, 3);
      expect(summary.completedTasks, 1);
      expect(summary.totalTasks, 2);
    });

    test('formatStudyDurationCompact memakai satuan terbesar', () {
      expect(formatStudyDurationCompact(Duration.zero), '0 Mnt');
      expect(formatStudyDurationCompact(const Duration(minutes: 45)), '45 Mnt');
      expect(formatStudyDurationCompact(const Duration(minutes: 59)), '59 Mnt');
      expect(formatStudyDurationCompact(const Duration(minutes: 60)), '1 Jam');
      expect(formatStudyDurationCompact(const Duration(minutes: 150)), '2 Jam');
      expect(
        formatStudyDurationCompact(const Duration(minutes: 3600)),
        '60 Jam',
      );
      expect(formatStudyDurationCompact(const Duration(minutes: -5)), '0 Mnt');
    });
  });
}
