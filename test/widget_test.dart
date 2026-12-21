import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/screens/root_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('PhotoSpot boots with the root shell', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(testApp(home: const RootShell()));

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.text('Find the light.'), findsOneWidget);

    // `PressButton`'s Semantics has container: false, so its label merges into
    // the hero's single node (greeting + headline + pill) and bySemanticsLabel
    // can no longer match it exactly. Match the widget that claims the label —
    // the same form nav_bar_test uses for 'Home'.
    final searchPill = find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.label == 'Search photo spots',
      description: 'the search pill',
    );
    expect(searchPill, findsOneWidget);
    expect(
      find.descendant(
        of: searchPill,
        matching: find.text('Search nearby...'),
      ),
      findsOneWidget,
      reason: 'the hero pill carries its own fill and a readable label',
    );
    expect(
      find.bySemanticsLabel('Add a spot'),
      findsWidgets,
      reason: 'the add action lives in the bar',
    );
  });
}
