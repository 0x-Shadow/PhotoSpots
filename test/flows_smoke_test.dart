import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/screens/root_shell.dart';
import 'package:photospot/widgets/place_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

void _pop(WidgetTester tester) {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('detail, categories, submit, profile and plan flows lay out', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testApp(home: const RootShell()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    // Categories.
    await tester.scrollUntilVisible(
      find.text('See all').first,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('See all').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Categories'), findsWidgets);
    expect(tester.takeException(), isNull);
    _pop(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // Spot detail via the golden-hour rail (scroll back to the top first).
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, 1400),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Best at golden hour'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(TopPickCard).first);
    await tester.pump();
    await tester.tap(find.byType(TopPickCard).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Get Directions'), findsOneWidget);
    expect(tester.takeException(), isNull);
    _pop(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // Submit flow opens on the photo step. Back at the top of Home, where the
    // hero's add control sits.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Add a spot'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Show the spot at its best'), findsOneWidget);
    expect(tester.takeException(), isNull);
    _pop(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // Profile and its settings screen.
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsWidgets);
    expect(tester.takeException(), isNull);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    // Plan trip lives below the profile fold.
    await tester.scrollUntilVisible(
      find.text('Plan a trip'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    // scrollUntilVisible stops once the item is *built*, which can be inside
    // the cache extent but outside the viewport — the same trap line 54
    // avoids for TrendingCard.
    await tester.ensureVisible(find.text('Plan a trip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plan a trip').first);
    await tester.pumpAndSettle();
    expect(find.text('Plan Your Trip'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
