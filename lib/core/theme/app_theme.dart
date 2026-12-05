import 'package:flutter/material.dart';

/// =====================================================================
/// PALET WARNA STUDYFLOW
/// ---------------------------------------------------------------------
/// SEMENTARA masih abu-abu netral (mengikuti wireframe).
/// Saat color palette final sudah ditentukan, CUKUP ganti nilai di kelas
/// ini. Semua layar mengambil warna lewat `Theme.of(context).colorScheme`,
/// jadi tidak ada warna yang di-hardcode di layar mana pun.
/// =====================================================================
class AppColors {
  AppColors._();

  // Warna utama (tombol utama, FAB, checkbox aktif)
  static const Color primary = Color(0xFF1F1F1F);
  static const Color onPrimary = Color(0xFFFFFFFF);

  // Warna sekunder
  static const Color secondary = Color(0xFF616161);
  static const Color onSecondary = Color(0xFFFFFFFF);

  // Indikator tab aktif di navigasi bawah
  static const Color navIndicator = Color(0xFFE3E3E3);
  static const Color onNavIndicator = Color(0xFF1F1F1F);

  // Latar & teks
  static const Color background = Color(0xFFFFFFFF);
  static const Color onBackground = Color(0xFF1F1F1F);
  static const Color mutedText = Color(0xFF757575);

  // Permukaan kartu
  static const Color surfaceLow = Color(0xFFF5F5F5); // kartu jadwal
  static const Color surfaceHigh = Color(0xFFD4D4D4); // kartu kutipan

  // Garis tepi / pemisah
  static const Color outline = Color(0xFFBDBDBD);
  static const Color outlineVariant = Color(0xFFDDDDDD);

  // Error / terlambat
  static const Color error = Color(0xFFB3261E);
  static const Color onError = Color(0xFFFFFFFF);
}

class AppTheme {
  AppTheme._();

  /// Radius sudut kartu yang dipakai seragam di seluruh aplikasi.
  static const double radius = 12;

  static ThemeData get light {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      secondary: AppColors.secondary,
      onSecondary: AppColors.onSecondary,
      secondaryContainer: AppColors.navIndicator,
      onSecondaryContainer: AppColors.onNavIndicator,
      error: AppColors.error,
      onError: AppColors.onError,
      surface: AppColors.background,
      onSurface: AppColors.onBackground,
      onSurfaceVariant: AppColors.mutedText,
      surfaceContainerLow: AppColors.surfaceLow,
      surfaceContainerHighest: AppColors.surfaceHigh,
      outline: AppColors.outline,
      outlineVariant: AppColors.outlineVariant,
    );

    // TODO: tambahkan `fontFamily: '...'` di sini jika tim memilih font khusus.
    final base = ThemeData(useMaterial3: true, colorScheme: colorScheme);

    final textTheme = base.textTheme.copyWith(
      // Sapaan besar di Beranda ("Selamat Siang, User")
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontSize: 30,
        fontWeight: FontWeight.w400,
        height: 1.25,
      ),
      // Judul kartu jadwal
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w400,
      ),
      // Judul bagian ("Jadwal Hari Ini") & judul tugas
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    );

    return base.copyWith(
      textTheme: textTheme,
      scaffoldBackgroundColor: colorScheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 2,
        shape: const CircleBorder(),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: BorderSide(color: colorScheme.onSurface, width: 1.5),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 72,
        indicatorColor: colorScheme.secondaryContainer,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected
                ? colorScheme.onSecondaryContainer
                : colorScheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? colorScheme.onSurface : colorScheme.onSurfaceVariant,
          );
        }),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}