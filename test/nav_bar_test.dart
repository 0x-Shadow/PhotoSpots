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

  testWidgets('the add action is present on every tab', (tester) async {
    await _pumpApp(tester);
    expect(find.bySemanticsLabel('Add a spot'), findsOneWidget);

    for (final tab in ['Saved', 'Profile', 'Map', 'Home']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Add a spot'),
        findsOneWidget,
        reason: 'Add action vanished on $tab',
      );
    }
  });

  testWidgets('tapping add opens the submit flow', (tester) async {
    await _pumpApp(tester);

    await tester.tap(find.bySemanticsLabel('Add a spot'));
    await tester.pumpAndSettle();

    expect(find.text('Show the spot at its best'), findsOneWidget);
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
    expect(find.bySemanticsLabel('Add a spot'), findsOneWidget);
  });

  testWidgets('the bar frosts the content behind it and holds no FAB', (
    tester,
  ) async {
    await _pumpApp(tester);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    final bar = scaffold.bottomNavigationBar;
    expect(bar, isNotNull, reason: 'the narrow layout must keep a bottom bar');
    final inBar = find.byWidgetPredicate((w) => identical(w, bar));

    expect(
      find.descendant(of: inBar, matching: find.byType(BackdropFilter)),
      findsOneWidget,
      reason: 'the bar must frost what scrolls behind it',
    );
    expect(
      find.descendant(
        of: inBar,
        matching: find.bySemanticsLabel('Add a spot'),
      ),
      findsOneWidget,
      reason: 'Add must live inside the bar, not float over it',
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

    // From inside the extended body, where Scaffold has already rewritten
    // padding.bottom to the bar's own height: floatingBarTopOf must still
    // report lift + capsule + overhang + the *system* inset. Reading padding
    // here would add the bar twice and park the map's card ~96px too high.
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
          AppLayout.navBarAddOverhang +
          metrics.viewPadding.bottom,
      reason: 'viewPadding, not padding — extendBody has already rewritten padding',
    );

    // Each scrollable tab carries exactly one bottom Padding of
    // navBarClearance — not clearance + bar height, which would leave a dead
    // gap above every tab — and the full-bleed map carries none. Screens are
    // built on first visit, so assert while each one is onstage.
    Finder clearanceAbove(Type screen) => find.ancestor(
      of: find.byType(screen),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Padding &&
            w.padding == const EdgeInsets.only(bottom: AppLayout.navBarClearance),
      ),
    );

    expect(clearanceAbove(HomeScreen), findsOneWidget, reason: 'Home');

    await tester.tap(find.text('Saved').last);
    await tester.pumpAndSettle();
    expect(clearanceAbove(SavedScreen), findsOneWidget, reason: 'Saved');

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    expect(clearanceAbove(ProfileScreen), findsOneWidget, reason: 'Profile');

    await tester.tap(find.text('Map').last);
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
      final disc = tester.getRect(find.bySemanticsLabel('Add a spot'));
      expect(
        disc.top - list.bottom,
        greaterThanOrEqualTo(AppLayout.navBarClearance),
        reason: 'inset $inset: content is tucked under the glass '
            '(gap ${(disc.top - list.bottom).toStringAsFixed(1)})',
      );
    }
  });
}
