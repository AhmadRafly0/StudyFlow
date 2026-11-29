import 'package:flutter/material.dart';

/// Token visual fitur **Statistik & Profil**.
///
/// Nilai warna, radius, spacing, dan skala tipografi diekstrak dari berkas
/// desain `Layar Statistik.svg` dan `Layar Profil.svg` (palet putih/abu netral
/// dengan aksen biru `#007AFF` pada layar profil).
///
/// Token dipakai langsung oleh widget fitur `stats`, dengan `Theme.of(context)`
/// sebagai fallback agar tetap aman bila tema aplikasi berubah.
class StatsStyle {
  StatsStyle._();

  // ---------------------------------------------------------------------------
  // Palet warna
  // ---------------------------------------------------------------------------

  /// Latar halaman.
  static const Color pageBackground = Color(0xFFFFFFFF);

  /// Latar kartu ringkasan (flat, tanpa shadow).
  static const Color cardSurface = Color(0xFFF7F7F7);

  /// Latar panel informasi sekunder.
  static const Color panelSurface = Color(0xFFF1F1F1);

  /// Latar pill/tombol sekunder.
  static const Color pillSurface = Color(0xFFF1F1F1);

  /// Garis pemisah tipis.
  static const Color divider = Color(0xFFCCCCCC);

  /// Ikon chevron pada baris navigasi.
  static const Color chevron = Color(0xFFC7C7CC);

  /// Warna judul utama.
  static const Color title = Color(0xFF182135);

  /// Warna teks/ikon utama.
  static const Color ink = Color(0xFF1D1B20);

  /// Teks sekunder yang tetap lolos kontras (menggantikan #A3A3A4 dari desain).
  static const Color bodyMuted = Color(0xFF626264);

  /// Label sekunder (caption, sumbu grafik).
  static const Color labelMuted = Color(0xFF595959);

  /// Ikon netral.
  static const Color iconMuted = Color(0xFF666666);

  /// Latar tombol solid gelap.
  static const Color solidButton = Color(0xFF333333);

  /// Teks di atas latar gelap.
  static const Color onDark = Color(0xFFF7FAFC);

  /// Aksen biru (layar profil).
  static const Color accent = Color(0xFF007AFF);

  /// Warna progress tugas selesai.
  static const Color progressValue = Color(0xFF353945);

  /// Track progress (abu transparan).
  static const Color progressTrack = Color(0x52A3A3A4);

  // ---------------------------------------------------------------------------
  // Token grafik batang (fl_chart)
  // ---------------------------------------------------------------------------

  static const Color chartBar = Color(0xFF353945);
  static const Color chartBarHighlight = Color(0xFF007AFF);
  static const Color chartGrid = Color(0xFFE6E6E6);
  static const Color chartAxisLabel = Color(0xFF626264);
  static const Color chartTooltipBackground = Color(0xFF333333);
  static const double chartBarWidth = 12;
  static const double chartBarRadius = 4;
  static const double chartHeight = 180;

  // ---------------------------------------------------------------------------
  // Radius
  // ---------------------------------------------------------------------------

  static const double radiusCard = 16;
  static const double radiusPanel = 8;
  static const double radiusButton = 8;
  static const double radiusPill = 20;
  static const double radiusBadge = 4;
  static const double radiusAvatar = 28;

  // ---------------------------------------------------------------------------
  // Spacing (grid 8; tepi halaman 16dp)
  // ---------------------------------------------------------------------------

  static const double pagePadding = 16;
  static const double cardPadding = 16;
  static const double sectionGap = 24;
  static const double elementGap = 12;

  /// Ukuran minimum area sentuh (aksesibilitas Material).
  static const double minTouchTarget = 48;

  // ---------------------------------------------------------------------------
  // Tipografi
  // ---------------------------------------------------------------------------

  /// Angka/nilai besar pada kartu ringkasan (≈26 bold).
  static TextStyle valueStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.headlineMedium;
    return (base ?? const TextStyle()).copyWith(
      fontSize: 26,
      fontWeight: FontWeight.w700,
      color: title,
      height: 1.2,
    );
  }

  /// Judul seksi (≈20 bold).
  static TextStyle sectionTitleStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.titleLarge;
    return (base ?? const TextStyle()).copyWith(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: title,
    );
  }

  /// Judul kartu (≈18 semibold).
  static TextStyle cardTitleStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.titleMedium;
    return (base ?? const TextStyle()).copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      color: title,
    );
  }

  /// Teks isi (≈14 reguler).
  static TextStyle bodyStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyMedium;
    return (base ?? const TextStyle()).copyWith(
      fontSize: 14,
      color: bodyMuted,
    );
  }

  /// Teks caption/label kecil (≈12).
  static TextStyle captionStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.bodySmall;
    return (base ?? const TextStyle()).copyWith(
      fontSize: 12,
      color: labelMuted,
    );
  }

  // ---------------------------------------------------------------------------
  // Helper dekorasi
  // ---------------------------------------------------------------------------

  /// Dekorasi kartu flat sesuai desain (tanpa shadow).
  static BoxDecoration cardDecoration({Color? color, double radius = radiusCard}) {
    return BoxDecoration(
      color: color ?? cardSurface,
      borderRadius: BorderRadius.circular(radius),
    );
  }
}
