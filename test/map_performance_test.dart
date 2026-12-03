import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/data/spot_repository.dart';
import 'package:photospot/screens/map_screen.dart';
import 'package:photospot/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

Widget _app() => testApp(home: Scaffold(body: MapScreen()));

Future<void> _pumpMap(WidgetTester tester) async {
  await tester.pumpWidget(_app());
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump(const Duration(milliseconds: 100));
}

List<Marker> _markers(WidgetTester tester) =>
    tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AppState.spots returns a stable instance until data changes', () {
    final state = AppState(MockSpotRepository());
    final a = state.spots;
    expect(identical(a, state.spots), isTrue);
    expect(state.spotsVersion, isA<int>());
    // Derived lists must not force a rebuild of the base list.
    final ignored = state.savedSpots;
    expect(ignored, isEmpty);
    expect(identical(a, state.spots), isTrue);
  });

  test('spot list identity changes when spots change', () async {
    final state = AppState(MockSpotRepository());
    await state.load();
    final before = state.spots;
    final versionBefore = state.spotsVersion;
    // toggleSave mutates the save count of a spot, which is part of `spots`.
    await state.toggleSave(before.first);
    expect(state.spotsVersion, greaterThan(versionBefore));
    expect(identical(state.spots, before), isFalse);
  });

  testWidgets('marker list is identical across two no-change builds', (
    tester,
  ) async {
    await _pumpMap(tester);
    final first = _markers(tester);
    expect(first, isNotEmpty);

    // Rebuild with equivalent widgets: same MapScreen state, no local change.
    await tester.pumpWidget(_app());
    await tester.pump();
    final second = _markers(tester);

    expect(identical(first, second), isTrue,
        reason: 'stable camera + state must reuse the exact Marker list');
  });

  testWidgets('marker list changes after a category filter tap', (
    tester,
  ) async {
    await _pumpMap(tester);
    final before = _markers(tester);

    await tester.tap(find.text('Nightlife').last);
    await tester.pump(const Duration(milliseconds: 100));
    final after = _markers(tester);

    expect(identical(before, after), isFalse,
        reason: 'filter changes must invalidate the marker memo');
    expect(after.length, lessThan(before.length));
  });

  testWidgets('marker list changes after a debounced search query', (
    tester,
  ) async {
    await _pumpMap(tester);
    final before = _markers(tester);

    await tester.enterText(find.byType(TextField).first, 'Senhora');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    final after = _markers(tester);

    expect(identical(before, after), isFalse,
        reason: 'query changes must invalidate the marker memo');
    expect(after.length, lessThan(before.length));
  });

  testWidgets('marker list changes after the sort order changes', (
    tester,
  ) async {
    await _pumpMap(tester);
    final before = _markers(tester);

    await tester.tap(find.bySemanticsLabel('Sort spots'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Top rated'));
    await tester.pumpAndSettle();
    final after = _markers(tester);

    expect(identical(before, after), isFalse,
        reason: 'sort changes must invalidate the marker memo');
  });
}
