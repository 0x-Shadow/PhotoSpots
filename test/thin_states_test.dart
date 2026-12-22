import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:photospot/data/spot_repository.dart';
import 'package:photospot/models/spot.dart';
import 'package:photospot/screens/profile_screen.dart';
import 'package:photospot/screens/saved_screen.dart';
import 'package:photospot/screens/spot_detail_screen.dart';
import 'package:photospot/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

class _FixtureRepository extends MockSpotRepository {
  @override
  Future<List<Spot>> fetchSpots() async => [
    for (var i = 0; i < 10; i++)
      Spot(
        id: 'spot-$i',
        title: 'Spot $i',
        city: 'Lisbon',
        location: const LatLng(38.72, -9.14),
        description: 'A view over the water.',
        photos: const [],
        createdAt: DateTime(2026, 12, 1),
      ),
  ];
}

Future<void> _pump(WidgetTester tester, Widget home, int savedCount) async {
  SharedPreferences.setMockInitialValues({
    AppState.savedIdsKey: [
      for (var i = 0; i < savedCount; i++) 'spot-$i',
    ],
  });
  await tester.pumpWidget(
    testApp(home: home, repository: _FixtureRepository()),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('saved shows the next-action prompt only for one or two saves', (
    tester,
  ) async {
    for (final count in [1, 2]) {
      await _pump(tester, const SavedScreen(), count);
      expect(
        find.text('Find more spots'),
        findsOneWidget,
        reason: '$count saved: the prompt should invite another discovery',
      );
      expect(find.text('Spot 0'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }

    await _pump(tester, const SavedScreen(), 3);
    expect(
      find.text('Find more spots'),
      findsNothing,
      reason: 'three saves is a list, not a thin state',
    );
    await tester.pumpWidget(const SizedBox.shrink());

    await _pump(tester, const SavedScreen(), 0);
    expect(find.text('No saved spots yet'), findsOneWidget);
    expect(
      find.text('Find more spots'),
      findsNothing,
      reason: 'the zero state has its own prompt; do not stack a second one',
    );
  });

  testWidgets('profile saves strip shows at most eight saves and opens one', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, const ProfileScreen(), 10);
    await tester.scrollUntilVisible(
      find.text('Your saves'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();

    expect(find.bySemanticsLabel('Open Spot 0'), findsOneWidget);
    expect(find.bySemanticsLabel('Open Spot 1'), findsOneWidget);
    final strip = tester.widget<ListView>(
      find.byWidgetPredicate(
        (w) => w is ListView && w.scrollDirection == Axis.horizontal,
      ),
    );
    final delegate = strip.childrenDelegate as SliverChildBuilderDelegate;
    // The separated builder counts each gap as a child: 8 items + 7 gaps.
    expect(
      (delegate.estimatedChildCount! + 1) ~/ 2,
      8,
      reason: 'the strip is capped at eight thumbnail saves',
    );

    await tester.tap(find.bySemanticsLabel('Open Spot 0'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SpotDetailScreen), findsOneWidget);
  });
}
