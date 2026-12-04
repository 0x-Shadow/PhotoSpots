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

  testWidgets('the indicator rides the spring onto the selected icon', (
    tester,
  ) async {
    await _pumpApp(tester);

    // The shell rebuilds the bar on every tab change, so the widget identity
    // is re-read per iteration rather than captured once.
    Finder barNow() {
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      final bar = scaffold.bottomNavigationBar!;
      return find.byWidgetPredicate((w) => identical(w, bar));
    }

    // The pill is the bar's only accentSoft-filled box now that each item
    // paints no highlight of its own.
    Finder pillNow() => find.descendant(
      of: barNow(),
      matching: find.byWidgetPredicate((w) {
        if (w is! DecoratedBox) return false;
        final decoration = w.decoration;
        return decoration is BoxDecoration &&
            decoration.color == AppColors.accentSoft;
      }),
    );

    const activeIcons = <String, IconData>{
      'Home': Icons.home_rounded,
      'Map': Icons.map_rounded,
      'Saved': Icons.bookmark_rounded,
      'Profile': Icons.person_rounded,
    };

    for (final entry in activeIcons.entries) {
      await tester.tap(find.text(entry.key).last);
      await tester.pumpAndSettle();

      expect(pillNow(), findsOneWidget, reason: 'no indicator on ${entry.key}');
      final pillCentre = tester.getCenter(pillNow());
      final iconCentre = tester.getCenter(
        find.descendant(
          of: barNow(),
          matching: find.byIcon(entry.value),
        ),
      );
      expect(
        pillCentre.dx,
        moreOrLessEquals(iconCentre.dx, epsilon: 1.0),
        reason: '${entry.key}: the pill is ${pillCentre.dx} '
            'against the icon at ${iconCentre.dx}',
      );
      expect(
        pillCentre.dy,
        moreOrLessEquals(iconCentre.dy, epsilon: 1.0),
        reason: '${entry.key}: the pill is ${pillCentre.dy} '
            'against the icon at ${iconCentre.dy}',
      );
    }
  });

  testWidgets('reduced motion removes the animation but keeps every control', (
    tester,
  ) async {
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

    await tester.tap(find.bySemanticsLabel('Add a spot'));
    await tester.pumpAndSettle();
    expect(
      find.text('Show the spot at its best'),
      findsOneWidget,
      reason: 'Add stopped working under reduced motion',
    );
    // The submit route covers the bar; back out before walking the tabs.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    for (final tab in ['Map', 'Saved', 'Profile', 'Home']) {
      await tester.tap(find.text(tab).last);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '$tab under reduced motion');
      expect(
        find.bySemanticsLabel('Add a spot'),
        findsOneWidget,
        reason: 'Add vanished on $tab under reduced motion',
      );
    }
  });
}
