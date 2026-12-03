import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/models/spot.dart';
import 'package:photospot/screens/photo_viewer_screen.dart';
import 'package:photospot/screens/spot_detail_screen.dart';
import 'package:photospot/widgets/spot_image.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('tapping a gallery photo opens the full-screen viewer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      testApp(home: const SpotDetailScreen(spotId: 'senhora-monte')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byType(SpotImage).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(PhotoViewerScreen), findsOneWidget);
    expect(find.byTooltip('Close photo'), findsOneWidget);

    await tester.tap(find.byTooltip('Close photo'));
    await tester.pumpAndSettle();

    expect(find.byType(PhotoViewerScreen), findsNothing);
  });

  testWidgets('a panorama photo opens in 360 mode and shows the badge', (
    tester,
  ) async {
    const panorama = SpotPhoto(
      id: 'pano',
      url: 'https://example.com/pano.jpg',
      isPanorama: true,
    );

    await tester.pumpWidget(
      testApp(
        home: const PhotoViewerScreen(
          photos: [panorama],
          initialIndex: 0,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('360° · drag to look around'), findsOneWidget);
  });

  testWidgets('a non-panorama photo shows zoom instead of the 360 badge', (
    tester,
  ) async {
    const photo = SpotPhoto(id: 'flat', url: 'https://example.com/flat.jpg');

    await tester.pumpWidget(
      testApp(
        home: const PhotoViewerScreen(photos: [photo], initialIndex: 0),
      ),
    );
    await tester.pump();

    expect(find.text('360° · drag to look around'), findsNothing);
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });
}
