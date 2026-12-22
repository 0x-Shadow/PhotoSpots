import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/theme/app_animations.dart';
import 'package:photospot/theme/app_theme.dart';
import 'package:photospot/theme/app_typography.dart';

void main() {
  group('light mode uses the daylight palette', () {
    setUp(() => AppColors.use(AppAppearance.light));

    test('daylight, ink and blue', () {
      expect(AppColors.background, const Color(0xFFF4F6FB));
      expect(AppColors.textPrimary, const Color(0xFF141821));
      expect(AppColors.accent, const Color(0xFF2865E3));
      expect(AppColors.star, const Color(0xFFF2B23E));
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

  group('dark mode uses the shared design', () {
    setUp(() => AppColors.use(AppAppearance.dark));

    test('ink ground, tinted white type, one blue signal', () {
      expect(AppColors.background, const Color(0xFF0B0F17));
      expect(AppColors.textPrimary, const Color(0xFFF2F5FA));
      expect(AppColors.accent, const Color(0xFF4C8DFF));
      expect(AppColors.isDark, isTrue);
      expect(AppTheme.dark.brightness, Brightness.dark);
    });

    test('cards sit above the ground with shared elevation geometry', () {
      double l(Color c) => 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
      expect(l(AppColors.surface), greaterThan(l(AppColors.background)));
      final darkShadow = AppShadows.card.single;
      AppColors.use(AppAppearance.light);
      final lightShadow = AppShadows.card.single;
      expect(darkShadow.blurRadius, lightShadow.blurRadius);
      expect(darkShadow.offset, lightShadow.offset);
      expect(darkShadow.spreadRadius, lightShadow.spreadRadius);
      AppColors.use(AppAppearance.dark);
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

      expect(
        ratio(AppColors.textPrimary, AppColors.background),
        greaterThan(4.5),
      );
      expect(
        ratio(AppColors.textSecondary, AppColors.surface),
        greaterThan(4.5),
      );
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
    late TextStyle display;
    late TextStyle headline;
    late TextStyle title;
    late TextStyle body;
    late TextStyle caption;
    late TextStyle label;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) {
            display = AppTypography.display(context);
            headline = AppTypography.headline(context);
            title = AppTypography.title(context);
            body = AppTypography.body(context);
            caption = AppTypography.caption(context);
            label = AppTypography.label(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(display.fontSize, 40);
    expect(display.fontWeight, FontWeight.w700);
    expect(display.height, 1.05);
    expect(display.letterSpacing, -1.2);
    expect(headline.fontSize, 28);
    expect(headline.fontFamily, 'Inter');
    expect(headline.fontWeight, FontWeight.w700);
    expect(headline.height, 1.15);
    expect(headline.letterSpacing, -0.8);
    expect(title.fontSize, 17);
    expect(title.fontWeight, FontWeight.w600);
    expect(title.height, 1.3);
    expect(title.letterSpacing, isNull);
    expect(body.fontSize, 15);
    expect(body.fontWeight, FontWeight.w400);
    expect(body.height, 1.5);
    expect(caption.fontSize, 12.5);
    expect(caption.fontWeight, FontWeight.w400);
    expect(caption.height, 1.4);
    expect(label.fontSize, 13);
    expect(label.fontWeight, FontWeight.w600);
    expect(label.height, 1.3);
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
      expect(
        sideOf(theme.bottomSheetTheme.shape)?.color,
        AppColors.glassBorder,
      );
      expect(sideOf(theme.dialogTheme.shape)?.color, AppColors.glassBorder);
      expect(sideOf(theme.snackBarTheme.shape)?.color, AppColors.glassBorder);
    }
  });
}
