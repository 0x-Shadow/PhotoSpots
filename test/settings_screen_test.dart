import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/app_info.dart';
import 'package:photospot/screens/profile_screen.dart';
import 'package:photospot/screens/settings_screen.dart';
import 'package:photospot/state/settings_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

Widget _app({Widget home = const SettingsScreen()}) => testApp(home: home);

/// Settings is a hub: open a page by its row label.
Future<void> _openPage(WidgetTester tester, String label) async {
  await tester.pumpWidget(_app());
  await tester.pump();
  final row = find.text(label);
  await tester.scrollUntilVisible(
    row,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('the site URL derives from the repository, with a SITE_URL override', () {
    expect(
      AppInfo.sitePage.toString(),
      'https://0x-shadow.github.io/PhotoSpots/',
    );
  });

  testWidgets('the hub holds one row per page, not every setting', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    expect(find.text('Account'), findsWidgets);
    expect(find.text('Feed'), findsOneWidget);
    expect(find.text('Map & display'), findsOneWidget);
    expect(find.text('Data & storage'), findsOneWidget);
    expect(find.text('About, updates & legal'), findsOneWidget);
    // None of the deep settings leak onto the hub.
    expect(find.text('CARTO dark'), findsNothing);
    expect(find.text('Personalized recommendations'), findsNothing);
    expect(find.text('Privacy Policy'), findsNothing);
  });

  testWidgets('About page offers the Website row', (tester) async {
    await _openPage(tester, 'About, updates & legal');
    await tester.scrollUntilVisible(
      find.text('Website'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Website'), findsOneWidget);
    expect(find.bySemanticsLabel('Website'), findsOneWidget);
  });

  testWidgets('the map style persists', (tester) async {
    await _openPage(tester, 'Map & display');

    final street = find.text('Street');
    await tester.scrollUntilVisible(
      street,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(street);
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(SettingsState.mapStyleKey), 'street');
  });

  testWidgets('CARTO without a key stays disabled with an inline hint', (
    tester,
  ) async {
    await _openPage(tester, 'Map & display');

    final carto = find.text('CARTO dark');
    await tester.scrollUntilVisible(
      carto,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(carto);
    await tester.pumpAndSettle();

    expect(
      find.text('Paste a CARTO API key to use this style.'),
      findsOneWidget,
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(SettingsState.mapStyleKey), isNull);
  });

  testWidgets('guest settings expose an honest account state and legal docs', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    expect(find.text('Browsing as guest'), findsOneWidget);
    expect(find.text('Edit profile'), findsNothing);

    await tester.tap(find.text('Browsing as guest'));
    await tester.pumpAndSettle();
    expect(find.text('You are'), findsOneWidget);
    expect(find.text('Guest'), findsOneWidget);
    expect(find.text('Delete account'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await _openPage(tester, 'About, updates & legal');
    final privacy = find.text('Privacy Policy');
    await tester.scrollUntilVisible(
      privacy,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(privacy);
    await tester.pumpAndSettle();
    expect(find.text('How PhotoSpot handles your data'), findsOneWidget);
  });

  testWidgets('profile reaches settings and has no Preferences sheet', (
    tester,
  ) async {
    await tester.pumpWidget(_app(home: const ProfileScreen()));
    await tester.pump();

    expect(find.text('Preferences'), findsNothing);
    final entry = find.byIcon(Icons.settings_rounded);
    expect(entry, findsOneWidget);

    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });
}
