import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/screens/home_screen.dart';
import 'package:photospot/screens/map_screen.dart';
import 'package:photospot/screens/profile_screen.dart';
import 'package:photospot/screens/root_shell.dart';
import 'package:photospot/screens/saved_screen.dart';
import 'package:photospot/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

Widget _app() => testApp(home: const RootShell());

Future<void> _pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(_app());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('the bar holds four destinations and the add action', (
    tester,
  ) async {
    await _pumpApp(tester);

    expect(find.byType(FloatingActionButton), findsNothing);
    // Each destination label is painted once in the bar.
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Add'), findsOneWidget);
  });

  testWidgets('an add action is always in reach', (tester) async {
    await _pumpApp(tester);
    expect(find.bySemanticsLabel('Add a spot'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Add a spot'));
    await tester.pumpAndSettle();
    expect(find.text('Show the spot at its best'), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    // Profile keeps its own add control above the bar.
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Add a spot'), findsOneWidget);
  });

  testWidgets('the selected tab exposes semantics', (tester) async {
    await _pumpApp(tester);

    final home = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.label == 'Home' &&
          widget.properties.selected == true,
    );
    expect(home, findsOneWidget);
  });

  testWidgets('the wide rail also exposes the add action', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpApp(tester);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.bySemanticsLabel('Add a spot'), findsWidgets);
  });

  testWidgets('the bar is a solid capsule at night and holds no FAB', (
    tester,
  ) async {
    await _pumpApp(tester);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    final bar = scaffold.bottomNavigationBar;
    expect(bar, isNotNull, reason: 'the narrow layout must keep a bottom bar');
    final inBar = find.byWidgetPredicate((w) => identical(w, bar));

    expect(
      find.descendant(of: inBar, matching: find.byType(BackdropFilter)),
      findsNothing,
      reason: 'night surfaces are opaque; the bar never samples the page',
    );
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('the shell pads scrollable tabs by exactly navBarClearance', (
    tester,
  ) async {
    await _pumpApp(tester);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(
      scaffold.extendBody,
      isTrue,
      reason: 'without extendBody nothing scrolls behind the glass',
    );

    final bodyCtx = tester.element(find.byType(HomeScreen));
    final metrics = MediaQuery.of(bodyCtx);
    expect(
      metrics.padding.bottom,
      greaterThan(metrics.viewPadding.bottom),
      reason: 'extendBody must have rewritten padding for this to mean anything',
    );
    expect(
      AppLayout.floatingBarTopOf(bodyCtx),
      AppLayout.navBarLift +
          AppLayout.navBarHeight +
          metrics.viewPadding.bottom,
      reason: 'viewPadding, not padding — extendBody has already rewritten padding',
    );

    Finder clearanceAbove(Type screen) => find.ancestor(
      of: find.byType(screen),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Padding &&
            w.padding == const EdgeInsets.only(bottom: AppLayout.navBarClearance),
      ),
    );

    expect(clearanceAbove(HomeScreen), findsOneWidget, reason: 'Home');

    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(clearanceAbove(SavedScreen), findsOneWidget, reason: 'Saved');

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(clearanceAbove(ProfileScreen), findsOneWidget, reason: 'Profile');

    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();
    expect(find.byType(MapScreen), findsOneWidget);
    expect(
      clearanceAbove(MapScreen),
      findsNothing,
      reason: 'the map is full-bleed and sets its own inset',
    );
  });

  testWidgets('content clears the floating bar at every gesture inset', (
    tester,
  ) async {
    for (final inset in [0.0, 34.0]) {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        testApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: EdgeInsets.only(top: 24, bottom: inset),
                viewPadding: EdgeInsets.only(top: 24, bottom: inset),
              ),
              child: const RootShell(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      final list = tester.getRect(find.byType(ListView).first);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      final bar = find.byWidgetPredicate(
        (w) => identical(w, scaffold.bottomNavigationBar),
      );
      final barRect = tester.getRect(bar);
      expect(
        barRect.top - list.bottom,
        greaterThanOrEqualTo(0),
        reason: 'inset $inset: content is tucked under the glass',
      );
    }
  });

  testWidgets('the selected destination is lit', (tester) async {
    await _pumpApp(tester);

    // The selected destination paints its filled icon; the others stay
    // outlined. Selection is colour and glyph, not a sliding underline.
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    expect(find.byIcon(Icons.home_outlined), findsNothing);

    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.map_rounded), findsOneWidget);
    expect(find.byIcon(Icons.home_outlined), findsOneWidget);
  });

  testWidgets('reduced motion keeps every control', (tester) async {
    await tester.pumpWidget(
      testApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: const RootShell(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final tab in ['Map', 'Saved', 'Profile', 'Home']) {
      await tester.tap(find.text(tab));
      await tester.pump();
      expect(
        tester.takeException(),
        isNull,
        reason: '$tab under reduced motion',
      );
    }
  });
}
