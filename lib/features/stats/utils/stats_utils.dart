import '../../../models/session_model.dart';
import '../../../models/task_model.dart';
import '../models/stats_summary.dart';

/// Singkatan nama hari dalam Bahasa Indonesia, indeks 0 = Senin.
const List<String> weekdayShortLabelsId = <String>[
  'Sen',
  'Sel',
  'Rab',
  'Kam',
  'Jum',
  'Sab',
  'Min',
];

/// Singkatan nama bulan dalam Bahasa Indonesia, indeks 0 = Januari.
const List<String> monthShortNamesId = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Nama bulan lengkap dalam Bahasa Indonesia, indeks 0 = Januari.
const List<String> monthLongNamesId = <String>[
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Membangun statistik harian untuk 7 hari terakhir (hari ini + 6 hari
/// sebelumnya) berdasarkan tanggal lokal dari [now].
///
/// Sesi dikelompokkan memakai [SessionModel.date] (waktu selesai) yang
/// dikonversi ke tanggal lokal. Sesi di luar rentang diabaikan, sedangkan
/// beberapa sesi pada hari yang sama dijumlahkan. Hasil selalu berisi tepat
/// 7 item dan urut kronologis dari hari tertua sampai hari ini.
List<DailyStudyStat> buildDailyStudyStats(
  List<SessionModel> sessions, {
  required DateTime now,
}) {
  const dayCount = StudyStatsSummary.dayCount;
  final today = startOfLocalDay(now);
  // Dipakai sebagai acuan perhitungan selisih hari agar aman terhadap
  // perubahan zona waktu (mis. daylight saving) pada perangkat pengguna.
  final todayUtc = DateTime.utc(today.year, today.month, today.day);

  final minutesPerDay = List<int>.filled(dayCount, 0);
  final sessionsPerDay = List<int>.filled(dayCount, 0);

  for (final session in sessions) {
    final sessionDay = startOfLocalDay(session.date);
    final sessionUtc = DateTime.utc(
      sessionDay.year,
      sessionDay.month,
      sessionDay.day,
    );
    final daysAgo = todayUtc.difference(sessionUtc).inDays;
    if (daysAgo < 0 || daysAgo >= dayCount) continue;

    final index = dayCount - 1 - daysAgo;
    minutesPerDay[index] += session.durationMinutes < 0
        ? 0
        : session.durationMinutes;
    sessionsPerDay[index] += 1;
  }

  return List<DailyStudyStat>.generate(dayCount, (index) {
    final daysAgo = dayCount - 1 - index;
    return DailyStudyStat(
      date: DateTime(today.year, today.month, today.day - daysAgo),
      durationMinutes: minutesPerDay[index],
      sessionCount: sessionsPerDay[index],
    );
  }, growable: false);
}

/// Membangun ringkasan statistik belajar dari sesi dan tugas yang diberikan.
///
/// Hanya sesi pada 7 hari terakhir yang dihitung. `totalDuration` adalah
/// akumulasi menit dari `dailyStats` sehingga selalu konsisten dengan grafik
/// harian.
StudyStatsSummary buildStudyStatsSummary({
  required List<SessionModel> sessions,
  required List<TaskModel> tasks,
  required DateTime now,
}) {
  final dailyStats = buildDailyStudyStats(sessions, now: now);

  var totalMinutes = 0;
  var totalSessions = 0;
  for (final day in dailyStats) {
    totalMinutes += day.durationMinutes;
    totalSessions += day.sessionCount;
  }

  var completedTasks = 0;
  for (final task in tasks) {
    if (task.isDone) completedTasks += 1;
  }

  // Total sepanjang waktu dipakai kartu metrik pada halaman Profil.
  var allTimeMinutes = 0;
  for (final session in sessions) {
    if (session.durationMinutes > 0) {
      allTimeMinutes += session.durationMinutes;
    }
  }

  return StudyStatsSummary(
    totalDuration: Duration(minutes: totalMinutes),
    totalSessions: totalSessions,
    completedTasks: completedTasks,
    totalTasks: tasks.length,
    dailyStats: dailyStats,
    allTimeDuration: Duration(minutes: allTimeMinutes),
    allTimeSessions: sessions.length,
  );
}

/// Format durasi belajar menjadi teks Indonesia tanpa detik.
///
/// Contoh: `2 jam 30 mnt`, `1 jam`, `45 mnt`, `0 mnt`.
String formatStudyDuration(Duration duration) {
  final totalMinutes = duration.inMinutes < 0 ? 0 : duration.inMinutes;
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;

  if (hours <= 0) return '$minutes mnt';
  if (minutes == 0) return '$hours jam';
  return '$hours jam $minutes mnt';
}

/// Format durasi ringkas untuk kartu metrik, mis. `60 Jam`, `45 Mnt`, `0 Mnt`.
///
/// Hanya satuan terbesar yang ditampilkan (jam bila >= 1 jam, selain itu menit)
/// agar nilai muat pada kolom metrik yang sempit.
String formatStudyDurationCompact(Duration duration) {
  final totalMinutes = duration.inMinutes < 0 ? 0 : duration.inMinutes;
  final hours = totalMinutes ~/ 60;
  if (hours > 0) return '$hours Jam';
  return '${totalMinutes % 60} Mnt';
}

/// Singkatan nama hari lokal, mis. `Sen` sampai `Min`.
String weekdayShortLabel(DateTime date) =>
    weekdayShortLabelsId[date.weekday - 1];

/// Tanggal singkat Bahasa Indonesia, mis. `29 Nov 2026`.
String formatShortDateId(DateTime date) =>
    '${date.day} ${monthShortNamesId[date.month - 1]} ${date.year}';

/// Tanggal lengkap Bahasa Indonesia, mis. `29 November 2026`.
String formatLongDateId(DateTime date) =>
    '${date.day} ${monthLongNamesId[date.month - 1]} ${date.year}';

/// Label tooltip grafik, mis. `Sab, 29 Nov 2026`.
String formatChartTooltipDate(DateTime date) =>
    '${weekdayShortLabel(date)}, ${formatShortDateId(date)}';

/// `true` bila kedua nilai jatuh pada tanggal lokal yang sama.
bool isSameLocalDay(DateTime a, DateTime b) {
  final localA = a.toLocal();
  final localB = b.toLocal();
  return localA.year == localB.year &&
      localA.month == localB.month &&
      localA.day == localB.day;
}

/// Awal hari (pukul 00:00) pada zona waktu lokal untuk [date].
DateTime startOfLocalDay(DateTime date) {
  final local = date.toLocal();
  return DateTime(local.year, local.month, local.day);
}
