import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:photospot/data/spot_repository.dart';
import 'package:photospot/screens/submit_screen.dart';
import 'package:photospot/services/photo_picker.dart';
import 'package:photospot/state/app_state.dart';
import 'package:photospot/theme/app_theme.dart';
import 'package:photospot/widgets/spot_details_form.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/gps_jpeg.dart';
import 'helpers/test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('initial pin', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('prefers a cached fix over the demo seed', () async {
      SharedPreferences.setMockInitialValues({
        AppState.lastLatKey: 48.8566,
        AppState.lastLngKey: 2.3522,
      });
      final state = AppState(MockSpotRepository());
      await state.load();

      expect(
        SubmitScreen.initialPin(state),
        const LatLng(48.8566, 2.3522),
      );
    });

    test('uses the visible map centre when no fix is cached', () async {
      final state = AppState(MockSpotRepository());
      await state.load();
      expect(
        SubmitScreen.initialPin(state, mapCenter: const LatLng(41.0, -8.0)),
        const LatLng(41.0, -8.0),
      );
    });
  });

  group('photo location', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    tearDown(() {
      PhotoPicker.debugOverride = null;
    });

    Future<void> pumpSubmit(
      WidgetTester tester, {
      required Uint8List bytes,
    }) async {
      tester.view.physicalSize = const Size(800, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      PhotoPicker.debugOverride = (_) async => bytes;
      final state = AppState(MockSpotRepository());
      await state.load();
      await tester.pumpWidget(
        testApp(home: const SubmitScreen(), appState: state),
      );
      await tester.pump();
      await tester.tap(find.text('Gallery').first);
      // Let the pick future resolve, the step switch animate, and the reverse
      // geocode timer (450 ms) run out against the test HTTP stub.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 7));
    }

    testWidgets('a photo with GPS moves the pin and centers the map', (
      tester,
    ) async {
      await pumpSubmit(
        tester,
        bytes: jpegWithGps(latSec: 20.28, lngSec: 21.48),
      );

      const expected = LatLng(38.7223, -9.1393);
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      final center = map.mapController!.camera.center;
      expect(center.latitude, closeTo(expected.latitude, 1e-4));
      expect(center.longitude, closeTo(expected.longitude, 1e-4));
      expect(
        find.text('Pinned from photo GPS · drag map to adjust'),
        findsOneWidget,
      );
    });

    testWidgets('a photo without GPS keeps the pin and says so', (
      tester,
    ) async {
      await pumpSubmit(
        tester,
        bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
      );

      expect(
        find.text('No location in this photo — set the pin on the map.'),
        findsOneWidget,
      );
      expect(
        find.text('No photo GPS · drag map or search below'),
        findsOneWidget,
      );
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      final center = map.mapController!.camera.center;
      expect(center.latitude, closeTo(AppState.fallbackCenter.latitude, 1e-6));
      expect(
        center.longitude,
        closeTo(AppState.fallbackCenter.longitude, 1e-6),
      );
    });
  });

  testWidgets('publish is blocked without a name and explains why', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = SpotDraftController();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: SpotDetailsForm(
            controller: controller,
            initialName: '',
            initialCity: '',
          ),
        ),
      ),
    );

    final publish = find.byKey(const ValueKey('details_publish'));
    expect(publish, findsOneWidget);
    await tester.tap(publish);
    await tester.pump();

    expect(
      find.text('Give the spot a name to publish.'),
      findsOneWidget,
    );
    expect(controller.canPublish, isFalse);
  });
}
