import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/theme/app_animations.dart';
import 'package:photospot/theme/app_theme.dart';
import 'package:photospot/theme/app_typography.dart';

void main() {
  group('light mode keeps the warm paper system', () {
    setUp(() => AppColors.use(AppAppearance.light));

    test('paper, ink and terracotta', () {
      expect(AppColors.background, const Color(0xFFF5F3EE));
      expect(AppColors.textPrimary, const Color(0xFF1B1813));
      expect(AppColors.accent, const Color(0xFFC2410C));
      expect(AppColors.star, const Color(0xFFE0A100));
      expect(AppTheme.light.brightness, Brightness.light);
    });

    test('glass stays light, never grey', () {
      for (final fill in [
        AppColors.glassFillTop,
        AppColors.glassFillBottom,
        AppColors.glassScrim,
        AppColors.glassControl,
      ]) {
        final luminance = 0.2126 * fill.r + 0.7152 * fill.g + 0.0722 * fill.b;
        expect(
          luminance,
          greaterThan(0.85),
          reason: '$fill is not light glass',
        );
      }
    });
  });

  group('dark mode is a second design, not an inversion', () {
    setUp(() => AppColors.use(AppAppearance.dark));

    test('ink ground, tinted white type, one blue signal', () {
      expect(AppColors.background, const Color(0xFF0B0F17));
      expect(AppColors.textPrimary, const Color(0xFFF2F5FA));
      expect(AppColors.accent, const Color(0xFF4C8DFF));
      expect(AppColors.isDark, isTrue);
      expect(AppTheme.dark.brightness, Brightness.dark);
    });

    test('cards sit lighter than the ground and shadows go away', () {
      double l(Color c) => 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
      expect(l(AppColors.surface), greaterThan(l(AppColors.background)));
      expect(AppShadows.card, isEmpty);
      expect(AppColors.background, isNot(const Color(0xFF000000)));
      expect(AppColors.textPrimary, isNot(const Color(0xFFFFFFFF)));
    });

    test('body type clears AA on the dark ground', () {
      double ratio(Color a, Color b) {
        final la = a.computeLuminance();
        final lb = b.computeLuminance();
        final hi = la > lb ? la : lb;
        final lo = la > lb ? lb : la;
        return (hi + 0.05) / (lo + 0.05);
      }

      expect(ratio(AppColors.textPrimary, AppColors.background), greaterThan(4.5));
      expect(ratio(AppColors.textSecondary, AppColors.surface), greaterThan(4.5));
    });
  });

  test('every platform uses the shared, instant page transition', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final builders = theme.pageTransitionsTheme.builders;
      for (final platform in TargetPlatform.values) {
        expect(
          builders[platform],
          isA<AppPageTransitionsBuilder>(),
          reason: '${platform.name} should use the shared transition',
        );
      }
    }
  });

  testWidgets('typography roles resolve from the theme', (tester) async {
    AppColors.use(AppAppearance.light);
    late TextStyle headline;
    late TextStyle label;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) {
            headline = AppTypography.headline(context);
            label = AppTypography.label(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(headline.fontSize, 32);
    expect(headline.fontFamily, 'Inter');
    expect(headline.fontWeight, FontWeight.w700);
    expect(label.fontFamily, 'Inter');
  });

  test('lists no longer stagger in', () {
    expect(AppMotion.staggerDelay(0), Duration.zero);
    expect(AppMotion.staggerDelay(4), Duration.zero);
    expect(AppMotion.staggerDelay(99), Duration.zero);
  });

  test('every overlay carries the glass rim', () {
    for (final appearance in AppAppearance.values) {
      AppColors.use(appearance);
      final theme = AppTheme.forAppearance(appearance);
      BorderSide? sideOf(ShapeBorder? s) =>
          (s as RoundedRectangleBorder?)?.side;
      expect(sideOf(theme.bottomSheetTheme.shape)?.color, AppColors.glassBorder);
      expect(sideOf(theme.dialogTheme.shape)?.color, AppColors.glassBorder);
      expect(sideOf(theme.snackBarTheme.shape)?.color, AppColors.glassBorder);
    }
  });
}
