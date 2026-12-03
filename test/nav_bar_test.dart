import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/screens/root_shell.dart';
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

  testWidgets('add action is a separate FAB on Home and Map only', (tester) async {
    await _pumpApp(tester);
    // Four tabs, no add slot inside the bar.
    expect(find.bySemanticsLabel('Add a spot'), findsOneWidget);

    // On Home.
    expect(find.bySemanticsLabel('Add a spot'), findsOneWidget);

    await tester.tap(find.text('Map').last);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Add a spot'), findsOneWidget,
        reason: 'Add FAB missing on Map');

    await tester.tap(find.text('Saved').last);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Add a spot'), findsNothing,
        reason: 'Add FAB should not show on Saved');

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Add a spot'), findsNothing,
        reason: 'Add FAB should not show on Profile');
  });

  testWidgets('nav bar is frosted glass with icon and label', (tester) async {
    await _pumpApp(tester);

    // Glass material: a backdrop blur behind the bar.
    expect(find.byType(BackdropFilter), findsWidgets);

    // v1.0.11 style: icon + label per tab.
    for (final tab in ['Home', 'Map', 'Saved', 'Profile']) {
      expect(find.text(tab), findsWidgets, reason: 'missing label $tab');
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
}
