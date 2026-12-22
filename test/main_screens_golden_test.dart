import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:photospot/data/spot_repository.dart';
import 'package:photospot/models/spot.dart';
import 'package:clock/clock.dart';
import 'package:photospot/screens/map_screen.dart';
import 'package:photospot/screens/profile_screen.dart';
import 'package:photospot/screens/root_shell.dart';
import 'package:photospot/screens/saved_screen.dart';
import 'package:photospot/screens/search_screen.dart';
import 'package:photospot/screens/settings_screen.dart';
import 'package:photospot/screens/spot_detail_screen.dart';
import 'package:photospot/screens/submit_screen.dart';
import 'package:photospot/state/app_state.dart';
import 'package:photospot/state/settings_state.dart';
import 'package:photospot/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

// Generate and compare with --dart-define=APP_VERSION=1.0.0 so release
// version changes do not alter the profile and settings screenshots.

class _FixtureRepository extends MockSpotRepository {
  _FixtureRepository(this.photo);
  final Uint8List photo;

  @override
  Future<List<Spot>> fetchSpots() async => [
    Spot(
      id: 'fixture',
      title: 'Coastal viewpoint',
      city: 'Lisbon',
      location: const LatLng(38.72, -9.14),
      description: 'A view over the water.',
      photos: [SpotPhoto(id: 'cover', url: '', bytes: photo)],
      createdAt: DateTime(2026, 12, 1),
    ),
  ];
}

// A 1x1 flat-colour PNG. JPEG resampling differs slightly between CPUs,
// which made the photo screens differ on CI.
const photoBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGOIrpkJAAKmAXH312GZAAAAAElFTkSuQmCC';

void main() {
  testWidgets('main screens in both appearances', (tester) async {
    final previousErrorHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      // Test HTTP clients cannot fetch map tiles; the canvas still renders.
      if (details.exception is NetworkImageLoadException) return;
      previousErrorHandler?.call(details);
    };
    addTearDown(() => FlutterError.onError = previousErrorHandler);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => Directory.systemTemp.path,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        null,
      ),
    );
    final root = Platform.environment['FLUTTER_ROOT']!;
    final photo = base64Decode(photoBase64);
    await tester.runAsync(() async {
      await (FontLoader(
        'Inter',
      )..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
      final icons = await File(
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ).readAsBytes();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(ByteData.sublistView(icons)))).load();
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // Freeze the light countdown so Home and Detail goldens do not drift by
    // the minute between runs.
    await withClock(
      Clock.fixed(DateTime(2026, 6, 21, 15, 0)),
      () async {
    for (final appearance in AppAppearance.values) {
      AppColors.use(appearance);
      for (final entry in <String, Widget>{
        'home': const RootShell(),
        'saved': const SavedScreen(),
        'profile': const ProfileScreen(),
        'settings': const SettingsScreen(),
        'detail': const SpotDetailScreen(spotId: 'fixture'),
        'search': const SearchScreen(),
        'submit': const SubmitScreen(),
        'map': const Scaffold(body: MapScreen()),
      }.entries) {
        SharedPreferences.setMockInitialValues({
          AppState.savedIdsKey: ['fixture'],
          // Keep the Settings switch and the rendered appearance in sync.
          SettingsState.themeModeKey: appearance.name,
        });
        await tester.pumpWidget(
          testApp(
            home: entry.value,
            repository: _FixtureRepository(photo),
            appearance: appearance,
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump();
        // Let state-driven controls (the dark mode switch) finish settling.
        await tester.pump(const Duration(milliseconds: 400));
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/${appearance.name}-${entry.key}.png'),
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
      },
    );
  }, skip: Platform.environment['PHOTOSPOT_GOLDENS'] != '1');
}
