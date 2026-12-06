import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Token visual fitur **Statistik & Profil** berbasis tema aplikasi (**Calm Focus**).
///
/// Seluruh warna diambil secara dinamis melalui [Theme.of] (`colorScheme` dan
/// [AppCategoryColors]) agar konsisten dengan tema global, tetap aman saat
/// widget test merender layar dengan `MaterialApp` standar.
class StatsStyle {
  StatsStyle._();

  // ---------------------------------------------------------------------------
  // Akses token warna berbasis BuildContext
  // ---------------------------------------------------------------------------

  /// Latar halaman utama.
  static Color pageBackgroundOf(BuildContext context) =>
      Theme.of(context).colorScheme.surface;

  /// Latar kartu ringkasan.
  static Color cardSurfaceOf(BuildContext context) =>
      Theme.of(context).colorScheme.surfaceContainerLowest;

  /// Latar panel informasi sekunder (Pale Sage Surface).
  static Color panelSurfaceOf(BuildContext context) =>
      Theme.of(context).colorScheme.surfaceContainerLow;

  /// Garis pemisah tipis.
  static Color dividerOf(BuildContext context) =>
      Theme.of(context).colorScheme.outlineVariant;

  /// Warna judul utama.
  static Color titleOf(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface;

  /// Warna teks/ikon utama.
  static Color inkOf(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface;

  /// Teks sekunder isi.
  static Color bodyMutedOf(BuildContext context) =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  /// Label sekunder (caption, sumbu grafik).
  static Color labelMutedOf(BuildContext context) =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  /// Ikon pendukung.
  static Color iconMutedOf(BuildContext context) =>
      Theme.of(context).colorScheme.secondary;

  /// Latar tombol utama.
  static Color solidButtonOf(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  /// Teks di atas tombol utama.
  static Color onPrimaryOf(BuildContext context) =>
      Theme.of(context).colorScheme.onPrimary;

  /// Warna progress tugas selesai.
  static Color progressValueOf(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  /// Track progress.
  static Color progressTrackOf(BuildContext context) =>
      Theme.of(context).colorScheme.surfaceContainerHighest;

  // ---------------------------------------------------------------------------
  // Token grafik batang (fl_chart)
  // ---------------------------------------------------------------------------

  static Color chartBarOf(BuildContext context) =>
      Theme.of(context).colorScheme.secondary;

  static Color chartBarHighlightOf(BuildContext context) =>
      Theme.of(context).colorScheme.tertiary;

  static Color chartHighlightLabelOf(BuildContext context) =>
      AppColors.tertiaryText;

  static Color chartGridOf(BuildContext context) =>
      Theme.of(context).colorScheme.outlineVariant;

  static Color chartAxisLabelOf(BuildContext context) =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  static Color chartTooltipBackgroundOf(BuildContext context) =>
      Theme.of(context).colorScheme.inverseSurface;

  static Color chartTooltipForegroundOf(BuildContext context) =>
      Theme.of(context).colorScheme.onInverseSurface;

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
      color: titleOf(context),
      height: 1.2,
    );
  }

  /// Judul seksi (≈20 bold).
  static TextStyle sectionTitleStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.titleLarge;
    return (base ?? const TextStyle()).copyWith(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: titleOf(context),
    );
  }

  /// Judul kartu (≈18 semibold).
  static TextStyle cardTitleStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.titleMedium;
    return (base ?? const TextStyle()).copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      color: titleOf(context),
    );
  }

  /// Teks isi (≈14 reguler).
  static TextStyle bodyStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyMedium;
    return (base ?? const TextStyle()).copyWith(
      fontSize: 14,
      color: bodyMutedOf(context),
    );
  }

  /// Teks caption/label kecil (≈12).
  static TextStyle captionStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.bodySmall;
    return (base ?? const TextStyle()).copyWith(
      fontSize: 12,
      color: labelMutedOf(context),
    );
  }

  // ---------------------------------------------------------------------------
  // Helper dekorasi
  // ---------------------------------------------------------------------------

  /// Dekorasi kartu flat sesuai tema Calm Focus.
  static BoxDecoration cardDecorationOf(
    BuildContext context, {
    Color? color,
    double radius = radiusCard,
    bool bordered = true,
  }) {
    final colors = Theme.of(context).colorScheme;
    return BoxDecoration(
      color: color ?? cardSurfaceOf(context),
      borderRadius: BorderRadius.circular(radius),
      border: bordered ? Border.all(color: colors.outlineVariant) : null,
    );
  }
}
