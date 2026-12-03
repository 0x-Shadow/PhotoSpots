import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:photospot/data/spot_repository.dart';
import 'package:photospot/models/spot.dart';
import 'package:photospot/screens/spot_detail_screen.dart';
import 'package:photospot/state/app_state.dart';
import 'package:photospot/widgets/spot_image.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

class _NoPhotosRepo extends MockSpotRepository {
  static final spot = Spot(
    id: 'empty-spot',
    title: 'Empty spot',
    location: const LatLng(38.7, -9.14),
    photos: const [],
  );

  @override
  Future<List<Spot>> fetchSpots() async => [spot];

  @override
  Future<Spot?> fetchSpot(String spotId) async =>
      spotId == spot.id ? spot : null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AppState surfaces the unconfigured-backend error instead of hanging', () async {
    final state = AppState(const UnconfiguredSpotRepository());

    await state.load();

    expect(state.loading, isFalse);
    expect(state.error, isA<AppException>());
    expect(state.spots, isEmpty);
  });

  testWidgets('network photos show a loading placeholder, not a blank box', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    const photo = SpotPhoto(id: 'p', url: 'https://example.com/p.jpg');

    await tester.pumpWidget(
      const MaterialApp(
        home: Center(child: SpotImage(photo: photo, width: 200, height: 150)),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image).first);
    expect(image.loadingBuilder, isNotNull);
    expect((image.image as ResizeImage).width, 200);

    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('photos without a width decode at a bounded default size', (
    tester,
  ) async {
    const photo = SpotPhoto(id: 'p', url: 'https://example.com/p.jpg');

    await tester.pumpWidget(
      const MaterialApp(
        home: Center(child: SpotImage(photo: photo)),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image).first);
    expect(
      (image.image as ResizeImage).width,
      SpotImage.defaultCacheWidth,
    );
  });

  testWidgets('detail screen with zero photos does not throw', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState(_NoPhotosRepo());
    await state.load();

    await tester.pumpWidget(
      testApp(
        home: const SpotDetailScreen(spotId: 'empty-spot'),
        appState: state,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Empty spot'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
