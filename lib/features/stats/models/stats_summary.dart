/// Statistik belajar untuk satu hari pada kalender lokal.
///
/// [date] selalu dinormalisasi ke pukul 00:00 oleh fungsi agregasi di
/// `utils/stats_utils.dart`, sedangkan [durationMinutes] dan [sessionCount]
/// tidak pernah bernilai negatif.
class DailyStudyStat {
  /// Tanggal lokal yang sudah dinormalisasi ke pukul 00:00.
  final DateTime date;

  /// Total durasi belajar pada hari tersebut, dalam menit (>= 0).
  final int durationMinutes;

  /// Jumlah sesi belajar pada hari tersebut (>= 0).
  final int sessionCount;

  const DailyStudyStat({
    required this.date,
    required this.durationMinutes,
    required this.sessionCount,
  });
}

/// Ringkasan statistik belajar untuk 7 hari terakhir, termasuk hari ini.
class StudyStatsSummary {
  /// Banyaknya titik data harian yang selalu ditampilkan (7 hari).
  static const int dayCount = 7;

  /// Akumulasi durasi belajar selama 7 hari terakhir.
  final Duration totalDuration;

  /// Jumlah sesi belajar selama 7 hari terakhir.
  final int totalSessions;

  /// Jumlah tugas yang sudah selesai.
  final int completedTasks;

  /// Jumlah seluruh tugas.
  final int totalTasks;

  /// Akumulasi durasi belajar sepanjang waktu (di luar jendela 7 hari).
  ///
  /// Dipakai kartu metrik ringkas pada halaman Profil.
  final Duration allTimeDuration;

  /// Jumlah seluruh sesi belajar yang tercatat sepanjang waktu.
  final int allTimeSessions;

  /// Tepat [dayCount] item, kronologis dari hari tertua sampai hari ini.
  final List<DailyStudyStat> dailyStats;

  const StudyStatsSummary({
    required this.totalDuration,
    required this.totalSessions,
    required this.completedTasks,
    required this.totalTasks,
    required this.dailyStats,
    this.allTimeDuration = Duration.zero,
    this.allTimeSessions = 0,
  });

  /// Ringkasan kosong: 7 hari bernilai nol yang diakhiri tanggal [now].
  ///
  /// Dipakai sebagai nilai awal provider sebelum data Firestore datang.
  factory StudyStatsSummary.empty({required DateTime now}) {
    final today = _startOfLocalDay(now);
    final dailyStats = List<DailyStudyStat>.generate(dayCount, (index) {
      final daysAgo = dayCount - 1 - index;
      return DailyStudyStat(
        date: DateTime(today.year, today.month, today.day - daysAgo),
        durationMinutes: 0,
        sessionCount: 0,
      );
    }, growable: false);
    return StudyStatsSummary(
      totalDuration: Duration.zero,
      totalSessions: 0,
      completedTasks: 0,
      totalTasks: 0,
      dailyStats: dailyStats,
    );
  }

  /// Persentase tugas yang sudah selesai, dibulatkan dan dibatasi 0..100.
  ///
  /// Bernilai 0 bila belum ada tugas sama sekali.
  int get completionPercentage {
    if (totalTasks <= 0) return 0;
    final raw = (completedTasks / totalTasks * 100).round();
    if (raw < 0) return 0;
    if (raw > 100) return 100;
    return raw;
  }

  /// `true` bila ada aktivitas belajar pada 7 hari terakhir.
  bool get hasStudyData => totalSessions > 0 || totalDuration > Duration.zero;

  /// `true` bila user sudah pernah membuat tugas.
  bool get hasTasks => totalTasks > 0;
}

/// Data profil ringkas yang ditampilkan pada halaman statistik/profil.
class UserProfileData {
  /// Nama pengguna; boleh kosong bila belum diisi.
  final String name;

  /// Alamat email pengguna; boleh kosong.
  final String email;

  /// Waktu pendaftaran akun, bila tersedia.
  final DateTime? joinedAt;

  const UserProfileData({
    required this.name,
    required this.email,
    this.joinedAt,
  });

  /// Nama tampilan; 'Pengguna' bila [name] kosong atau hanya spasi.
  String get displayName {
    final trimmed = name.trim();
    return trimmed.isEmpty ? _fallbackDisplayName : trimmed;
  }

  /// Inisial maksimal dua huruf kapital untuk avatar.
  ///
  /// Diambil dari nama tampilan; bila nama belum diisi maka memakai huruf awal
  /// email; bila keduanya kosong maka memakai 'P'.
  String get initials {
    final fromName = _initialsFromName(name);
    if (fromName.isNotEmpty) return fromName;
    final fromEmail = _initialFromEmail(email);
    if (fromEmail.isNotEmpty) return fromEmail;
    return 'P';
  }

  /// Teks pengganti bila nama pengguna belum diisi.
  static const String _fallbackDisplayName = 'Pengguna';

  /// Mengambil huruf awal dari maksimal dua kata pertama [value].
  static String _initialsFromName(String value) {
    final words = value.trim().split(RegExp(r'\s+'));
    final buffer = StringBuffer();
    for (final word in words) {
      if (word.isEmpty) continue;
      buffer.write(word.substring(0, 1).toUpperCase());
      if (buffer.length >= 2) break;
    }
    return buffer.toString();
  }

  /// Mengambil satu huruf awal dari bagian lokal [value] (sebelum '@').
  static String _initialFromEmail(String value) {
    final localPart = value.trim().split('@').first.trim();
    final match = RegExp('[A-Za-z]').firstMatch(localPart);
    if (match != null) return match.group(0)!.toUpperCase();
    return localPart.isEmpty ? '' : localPart.substring(0, 1).toUpperCase();
  }
}

/// Normalisasi [date] ke awal hari pada zona waktu lokal perangkat.
DateTime _startOfLocalDay(DateTime date) {
  final local = date.toLocal();
  return DateTime(local.year, local.month, local.day);
}
