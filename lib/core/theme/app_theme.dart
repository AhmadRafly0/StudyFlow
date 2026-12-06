import 'package:flutter/material.dart';

/// =====================================================================
/// PALET WARNA STUDYFLOW — CALM FOCUS (SAGE GREEN & WARM NEUTRAL)
/// ---------------------------------------------------------------------
/// Menggunakan 1 mode warna tunggal (Light Mode) yang menenangkan mata,
/// dengan warna inti Deep Sage, Muted Moss, Soft Ochre, Warm Alabaster,
/// serta 4 warna kategori untuk Jadwal, Tugas, Catatan, dan Sesi Fokus.
/// =====================================================================
class AppColors {
  AppColors._();

  // Warna utama (tombol utama, FAB, tab aktif, checkbox aktif, progress)
  static const Color primary = Color(0xFF3A6B5C);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFFD4E8DF);
  static const Color onPrimaryContainer = Color(0xFF16382E);

  // Warna sekunder (ikon pendukung, sub-elemen, batang grafik non-aktif)
  static const Color secondary = Color(0xFF6B8E78);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color secondaryContainer = Color(0xFFDDE7E1);
  static const Color onSecondaryContainer = Color(0xFF1F3629);

  // Warna aksen / tersier (Start Focus, timer progress, highlight hari ini)
  static const Color tertiary = Color(0xFFD98A4E);
  static const Color onTertiary = Color(0xFF1E2421);
  static const Color tertiaryContainer = Color(0xFFFBE8D8);
  static const Color onTertiaryContainer = Color(0xFF5C2E0B);

  /// Teks bernuansa Soft Ochre yang memenuhi kontras WCAG AA di atas kartu terang.
  static const Color tertiaryText = Color(0xFF9A4E15);

  // Indikator tab aktif di navigasi bawah
  static const Color navIndicator = secondaryContainer;
  static const Color onNavIndicator = primary;

  // Latar & teks
  static const Color background = Color(0xFFF8F9F6);
  static const Color onBackground = Color(0xFF1E2421);
  static const Color mutedText = Color(0xFF525E58);

  // Permukaan kartu & permukaan bertingkat
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color surfacePaleSage = Color(0xFFEFF2EC);
  static const Color surfaceSageMist = Color(0xFFE4EAE2);

  // Garis tepi / pemisah
  static const Color outline = Color(0xFF737E78);
  static const Color outlineVariant = Color(0xFFDCE2DC);

  // Error / terlambat / aksi destruktif
  static const Color error = Color(0xFFB91C1C);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color errorContainer = Color(0xFFFCE8E6);
  static const Color onErrorContainer = Color(0xFF7F1D1D);

  /// Warna default kartu jadwal saat dokumen belum menentukan warna.
  static const int defaultScheduleColor = 0xFF3A6B5C;

  /// Kurasi 8 warna pilihan mata kuliah yang harmonis dengan palet Calm Focus.
  static const List<int> schedulePalette = <int>[
    0xFF3A6B5C, // Deep Sage (default)
    0xFF1D4ED8, // Schedule Blue
    0xFFD98A4E, // Soft Ochre
    0xFF6B8E78, // Muted Moss
    0xFFB45309, // Warm Amber
    0xFFB91C1C, // Terracotta Crimson
    0xFF6D5D9E, // Muted Lavender
    0xFF476C8A, // Slate Steel
  ];
}

/// Token warna kategori/tagging untuk Jadwal, Tugas, Catatan, dan Sesi Fokus.
@immutable
class AppCategoryColors extends ThemeExtension<AppCategoryColors> {
  const AppCategoryColors({
    required this.scheduleContainer,
    required this.scheduleOnContainer,
    required this.tasksContainer,
    required this.tasksOnContainer,
    required this.notesContainer,
    required this.notesOnContainer,
    required this.focusContainer,
    required this.focusOnContainer,
  });

  final Color scheduleContainer;
  final Color scheduleOnContainer;
  final Color tasksContainer;
  final Color tasksOnContainer;
  final Color notesContainer;
  final Color notesOnContainer;
  final Color focusContainer;
  final Color focusOnContainer;

  /// Nilai default Calm Focus; juga dipakai sebagai fallback aman saat widget test
  /// merender halaman tanpa memasang [AppTheme.light].
  static const AppCategoryColors calmFocus = AppCategoryColors(
    scheduleContainer: Color(0xFFE3EEFF),
    scheduleOnContainer: Color(0xFF1D4ED8),
    tasksContainer: Color(0xFFFCE8E6),
    tasksOnContainer: Color(0xFFB91C1C),
    notesContainer: Color(0xFFFEF3C7),
    notesOnContainer: Color(0xFFB45309),
    focusContainer: Color(0xFFDCFCE7),
    focusOnContainer: Color(0xFF15803D),
  );

  /// Mengambil token kategori dari [ThemeData], jatuh ke [calmFocus] bila belum dipasang.
  static AppCategoryColors of(BuildContext context) {
    return Theme.of(context).extension<AppCategoryColors>() ?? calmFocus;
  }

  @override
  AppCategoryColors copyWith({
    Color? scheduleContainer,
    Color? scheduleOnContainer,
    Color? tasksContainer,
    Color? tasksOnContainer,
    Color? notesContainer,
    Color? notesOnContainer,
    Color? focusContainer,
    Color? focusOnContainer,
  }) {
    return AppCategoryColors(
      scheduleContainer: scheduleContainer ?? this.scheduleContainer,
      scheduleOnContainer: scheduleOnContainer ?? this.scheduleOnContainer,
      tasksContainer: tasksContainer ?? this.tasksContainer,
      tasksOnContainer: tasksOnContainer ?? this.tasksOnContainer,
      notesContainer: notesContainer ?? this.notesContainer,
      notesOnContainer: notesOnContainer ?? this.notesOnContainer,
      focusContainer: focusContainer ?? this.focusContainer,
      focusOnContainer: focusOnContainer ?? this.focusOnContainer,
    );
  }

  @override
  AppCategoryColors lerp(covariant ThemeExtension<AppCategoryColors>? other, double t) {
    if (other is! AppCategoryColors) return this;
    return AppCategoryColors(
      scheduleContainer: Color.lerp(scheduleContainer, other.scheduleContainer, t)!,
      scheduleOnContainer: Color.lerp(scheduleOnContainer, other.scheduleOnContainer, t)!,
      tasksContainer: Color.lerp(tasksContainer, other.tasksContainer, t)!,
      tasksOnContainer: Color.lerp(tasksOnContainer, other.tasksOnContainer, t)!,
      notesContainer: Color.lerp(notesContainer, other.notesContainer, t)!,
      notesOnContainer: Color.lerp(notesOnContainer, other.notesOnContainer, t)!,
      focusContainer: Color.lerp(focusContainer, other.focusContainer, t)!,
      focusOnContainer: Color.lerp(focusOnContainer, other.focusOnContainer, t)!,
    );
  }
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
      primaryContainer: AppColors.primaryContainer,
      onPrimaryContainer: AppColors.onPrimaryContainer,
      secondary: AppColors.secondary,
      onSecondary: AppColors.onSecondary,
      secondaryContainer: AppColors.secondaryContainer,
      onSecondaryContainer: AppColors.onSecondaryContainer,
      tertiary: AppColors.tertiary,
      onTertiary: AppColors.onTertiary,
      tertiaryContainer: AppColors.tertiaryContainer,
      onTertiaryContainer: AppColors.onTertiaryContainer,
      error: AppColors.error,
      onError: AppColors.onError,
      errorContainer: AppColors.errorContainer,
      onErrorContainer: AppColors.onErrorContainer,
      surface: AppColors.background,
      onSurface: AppColors.onBackground,
      onSurfaceVariant: AppColors.mutedText,
      surfaceContainerLowest: AppColors.surfaceCard,
      surfaceContainerLow: AppColors.surfacePaleSage,
      surfaceContainer: AppColors.surfacePaleSage,
      surfaceContainerHigh: AppColors.surfaceSageMist,
      surfaceContainerHighest: AppColors.surfaceSageMist,
      outline: AppColors.outline,
      outlineVariant: AppColors.outlineVariant,
      inverseSurface: AppColors.onBackground,
      onInverseSurface: AppColors.background,
      inversePrimary: AppColors.primaryContainer,
    );

    final base = ThemeData(useMaterial3: true, colorScheme: colorScheme);

    final textTheme = base.textTheme.copyWith(
      // Sapaan besar di Beranda ("Selamat Siang, User")
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontSize: 30,
        fontWeight: FontWeight.w400,
        height: 1.25,
        color: colorScheme.onSurface,
      ),
      // Judul kartu jadwal
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w400,
        color: colorScheme.onSurface,
      ),
      // Judul bagian ("Jadwal Hari Ini") & judul tugas
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
    );

    return base.copyWith(
      extensions: const <ThemeExtension<dynamic>>[
        AppCategoryColors.calmFocus,
      ],
      textTheme: textTheme,
      scaffoldBackgroundColor: colorScheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLowest,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          disabledBackgroundColor: colorScheme.surfaceContainerHighest,
          disabledForegroundColor: colorScheme.onSurface.withValues(alpha: 0.38),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          side: BorderSide(color: colorScheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.primary,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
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
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colorScheme.primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(colorScheme.onPrimary),
        side: WidgetStateBorderSide.resolveWith((states) {
          final color = states.contains(WidgetState.selected)
              ? colorScheme.primary
              : colorScheme.outline;
          return BorderSide(color: color, width: 1.5);
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerLowest,
        hintStyle: TextStyle(color: colorScheme.onSurfaceVariant),
        labelStyle: TextStyle(color: colorScheme.onSurfaceVariant),
        prefixIconColor: colorScheme.secondary,
        suffixIconColor: colorScheme.onSurfaceVariant,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: colorScheme.error, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainerLowest,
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
                ? colorScheme.primary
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
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
        linearTrackColor: colorScheme.surfaceContainerHighest,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: TextStyle(color: colorScheme.onInverseSurface),
        actionTextColor: colorScheme.tertiary,
      ),
    );
  }
}
