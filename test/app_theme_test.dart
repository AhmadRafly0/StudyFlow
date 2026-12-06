import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/theme/app_theme.dart';

void main() {
  group('AppTheme & Calm Focus Palette', () {
    test('ColorScheme memakai seluruh token inti Calm Focus', () {
      final theme = AppTheme.light;
      final scheme = theme.colorScheme;

      expect(theme.useMaterial3, isTrue);
      expect(scheme.brightness, Brightness.light);
      expect(scheme.primary, const Color(0xFF3A6B5C));
      expect(scheme.onPrimary, const Color(0xFFFFFFFF));
      expect(scheme.secondary, const Color(0xFF6B8E78));
      expect(scheme.tertiary, const Color(0xFFD98A4E));
      expect(scheme.onTertiary, const Color(0xFF1E2421));
      expect(scheme.surface, const Color(0xFFF8F9F6));
      expect(scheme.surfaceContainerLowest, const Color(0xFFFFFFFF));
      expect(scheme.surfaceContainerLow, const Color(0xFFEFF2EC));
      expect(scheme.onSurface, const Color(0xFF1E2421));
      expect(theme.scaffoldBackgroundColor, const Color(0xFFF8F9F6));
    });

    test('AppCategoryColors terpasang di AppTheme.light sesuai spesifikasi', () {
      final categories = AppTheme.light.extension<AppCategoryColors>();
      expect(categories, isNotNull);

      expect(categories!.scheduleContainer, const Color(0xFFE3EEFF));
      expect(categories.scheduleOnContainer, const Color(0xFF1D4ED8));
      expect(categories.tasksContainer, const Color(0xFFFCE8E6));
      expect(categories.tasksOnContainer, const Color(0xFFB91C1C));
      expect(categories.notesContainer, const Color(0xFFFEF3C7));
      expect(categories.notesOnContainer, const Color(0xFFB45309));
      expect(categories.focusContainer, const Color(0xFFDCFCE7));
      expect(categories.focusOnContainer, const Color(0xFF15803D));
    });

    testWidgets(
      'AppCategoryColors.of fallback aman tanpa ThemeExtension',
      (tester) async {
        late AppCategoryColors resolved;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                resolved = AppCategoryColors.of(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(resolved, AppCategoryColors.calmFocus);
      },
    );

    testWidgets(
      'AppCategoryColors.of mengambil extension dari AppTheme.light saat terpasang',
      (tester) async {
        late AppCategoryColors resolved;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) {
                resolved = AppCategoryColors.of(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(resolved.scheduleContainer, const Color(0xFFE3EEFF));
        expect(resolved.focusOnContainer, const Color(0xFF15803D));
      },
    );

    test('copyWith dan lerp AppCategoryColors bekerja benar', () {
      const base = AppCategoryColors.calmFocus;
      final modified = base.copyWith(
        scheduleContainer: const Color(0xFF000000),
      );
      expect(modified.scheduleContainer, const Color(0xFF000000));
      expect(modified.tasksContainer, base.tasksContainer);

      final lerped = base.lerp(modified, 0.5);
      expect(
        lerped.scheduleContainer,
        Color.lerp(base.scheduleContainer, modified.scheduleContainer, 0.5),
      );
    });
  });
}
