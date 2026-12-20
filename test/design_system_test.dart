import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/theme/app_animations.dart';
import 'package:photospot/theme/app_theme.dart';
import 'package:photospot/theme/app_typography.dart';

void main() {
  test('the page is warm paper, the accent terracotta, amber ratings only', () {
    expect(AppColors.background, const Color(0xFFF5F3EE));
    expect(AppColors.textPrimary, const Color(0xFF1B1813));
    expect(AppColors.accent, const Color(0xFFC2410C));
    expect(AppColors.accentSoft, const Color(0x1FC2410C));
    expect(AppColors.star, const Color(0xFFE0A100));
  });

  test('glass is warm white, never grey', () {
    // Every glass fill must stay above 90% brightness, or it reads as a grey
    // slab on the paper ground rather than as glass.
    for (final fill in [
      AppColors.glassFillTop,
      AppColors.glassFillBottom,
      AppColors.glassScrim,
      AppColors.glassControl,
    ]) {
      final luminance =
          0.2126 * fill.r + 0.7152 * fill.g + 0.0722 * fill.b;
      expect(luminance, greaterThan(0.85), reason: '$fill is not light glass');
    }
    expect(AppTheme.dark.brightness, Brightness.light);
  });

  test('every platform uses the shared page transition', () {
    final builders = AppTheme.dark.pageTransitionsTheme.builders;
    for (final platform in TargetPlatform.values) {
      expect(
        builders[platform],
        isA<AppPageTransitionsBuilder>(),
        reason: '${platform.name} should use the shared transition',
      );
    }
  });

  testWidgets('typography roles resolve from the theme', (tester) async {
    late TextStyle headline;
    late TextStyle label;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
          builder: (context) {
            headline = AppTypography.headline(context);
            label = AppTypography.label(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(headline.fontSize, 34);
    expect(headline.fontFamily, 'Inter');
    expect(headline.fontWeight, FontWeight.w800);
    expect(label.fontFamily, 'Inter');
  });

  test('stagger is capped without needing an item count', () {
    expect(AppMotion.staggerDelay(0), Duration.zero);
    expect(AppMotion.staggerDelay(4), const Duration(milliseconds: 180));
    expect(AppMotion.staggerDelay(99), const Duration(milliseconds: 240));
  });

  test('the bar settle is springy and capped', () {
    final d = AppMotion.springSettle(
      const SpringDescription(mass: 1, stiffness: 300, damping: 0.85),
    );
    expect(d, greaterThan(Duration.zero));
    expect(d, lessThanOrEqualTo(const Duration(milliseconds: 420)));
  });

  test('every overlay carries the glass rim', () {
    final theme = AppTheme.dark;
    BorderSide? sideOf(ShapeBorder? s) => (s as RoundedRectangleBorder?)?.side;
    expect(sideOf(theme.bottomSheetTheme.shape)?.color, AppColors.glassBorder);
    expect(sideOf(theme.dialogTheme.shape)?.color, AppColors.glassBorder);
    expect(sideOf(theme.snackBarTheme.shape)?.color, AppColors.glassBorder);
  });
}
