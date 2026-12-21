import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/theme/app_theme.dart';
import 'package:photospot/widgets/glass.dart';

Color _over(Color top, Color bottom) {
  final a = top.a;
  return Color.fromARGB(
    255,
    (a * top.r * 255 + (1 - a) * bottom.r * 255).round(),
    (a * top.g * 255 + (1 - a) * bottom.g * 255).round(),
    (a * top.b * 255 + (1 - a) * bottom.b * 255).round(),
  );
}

double _luminance(Color c) => // standard WCAG relative luminance
    0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b);

double _lin(double v) =>
    v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
double _contrast(Color a, Color b) {
  final (hi, lo) = _luminance(a) > _luminance(b)
      ? (_luminance(a), _luminance(b))
      : (_luminance(b), _luminance(a));
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  testWidgets('flat form opens no BackdropFilter while blur does', (
    tester,
  ) async {
    addTearDown(() => AppColors.use(AppAppearance.dark));
    AppColors.use(AppAppearance.light);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GlassPanel(form: GlassForm.flat, child: SizedBox()),
        ),
      ),
    );
    expect(tester.widgetList(find.byType(BackdropFilter)), isEmpty);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GlassPanel(form: GlassForm.blur, child: SizedBox()),
        ),
      ),
    );
    expect(tester.widgetList(find.byType(BackdropFilter)), hasLength(1));
  });

  testWidgets('both appearances use the same glass structure', (tester) async {
    addTearDown(() => AppColors.use(AppAppearance.dark));
    for (final appearance in AppAppearance.values) {
      AppColors.use(appearance);
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(appearance),
          home: const Scaffold(
            body: GlassPanel(form: GlassForm.blur, child: SizedBox()),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);
      final gradients = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where(
            (box) =>
                box.decoration is BoxDecoration &&
                (box.decoration as BoxDecoration).gradient != null,
          );
      expect(gradients, isNotEmpty);
    }
  });

  testWidgets('strong tone paints a flat scrim and drops the white gradient', (
    tester,
  ) async {
    addTearDown(() => AppColors.use(AppAppearance.dark));
    AppColors.use(AppAppearance.light);

    Future<BoxDecoration> decoOf(GlassTone tone) async {
      const key = Key('panel');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GlassPanel(key: key, tone: tone, child: const SizedBox()),
          ),
        ),
      );
      // The panel's root is itself a Container (margin + shadow), so pick the
      // one that actually paints a fill rather than assuming the first.
      final fill = tester
          .widgetList<Container>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(Container),
            ),
          )
          .firstWhere((c) {
            final d = c.decoration;
            return d is BoxDecoration &&
                (d.color != null || d.gradient != null);
          });
      return fill.decoration! as BoxDecoration;
    }

    final strong = await decoOf(GlassTone.strong);
    expect(strong.color, AppColors.glassScrim);
    expect(
      strong.gradient,
      isNull,
      reason: 'a gradient over the scrim breaks AA',
    );

    final subtle = await decoOf(GlassTone.subtle);
    expect(subtle.color, isNull);
    expect(subtle.gradient, isNotNull, reason: 'subtle keeps today’s fill');
  });

  testWidgets('the specular is lit at the rim and gone by specularHeight', (
    tester,
  ) async {
    addTearDown(() => AppColors.use(AppAppearance.dark));
    AppColors.use(AppAppearance.light);

    const key = Key('panel');
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GlassPanel(key: key, child: SizedBox(width: 120, height: 76)),
        ),
      ),
    );
    final specular = tester
        .widgetList<Positioned>(
          find.descendant(
            of: find.byKey(key),
            matching: find.byType(Positioned),
          ),
        )
        .where((p) => p.height == GlassPanel.specularHeight);
    expect(
      specular,
      hasLength(1),
      reason: 'exactly one specular box, 10px tall',
    );
    expect(GlassPanel.specularOpacityAt(0), greaterThan(0));
    expect(GlassPanel.specularOpacityAt(GlassPanel.specularHeight), 0);
  });

  testWidgets('child semantics survive GlassPanel', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GlassPanel(
            child: Semantics(
              button: true,
              label: 'Inside the glass',
              child: const SizedBox(width: 48, height: 48),
            ),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Inside the glass'), findsOneWidget);
  });

  testWidgets('a glass control stays usable under reduced motion', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: GlassIconButton(
              icon: Icons.my_location_rounded,
              semanticLabel: 'Go to my location',
              onTap: () => tapped = true,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel('Go to my location'));
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });

  test(
    'both text tokens clear 4.5:1 at the brightest point a glyph can reach',
    () {
      final ground = _over(AppColors.glassScrim, const Color(0xFFFFFFFF));
      expect(
        _contrast(AppColors.textPrimary, ground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(AppColors.textSecondary, ground),
        greaterThanOrEqualTo(4.5),
      );
    },
  );

  test('no file outside glass.dart opens a BackdropFilter', () {
    final offenders = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (f) => f.path.endsWith('.dart') && !f.path.endsWith('glass.dart'),
        )
        .where((f) => f.readAsStringSync().contains('BackdropFilter'))
        .map((f) => f.path)
        .toList();
    expect(
      offenders,
      isEmpty,
      reason: 'every blur must go through GlassPanel, or the material forks',
    );
  });
}
