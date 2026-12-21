import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:photospot/data/spot_repository.dart';
import 'package:photospot/models/spot.dart';
import 'package:photospot/screens/profile_screen.dart';
import 'package:photospot/screens/root_shell.dart';
import 'package:photospot/screens/saved_screen.dart';
import 'package:photospot/screens/settings_screen.dart';
import 'package:photospot/state/app_state.dart';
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

void main() {
  testWidgets('main screens in both appearances', (tester) async {
    final root = Platform.environment['FLUTTER_ROOT']!;
    final photo = (await tester.runAsync(() async {
      final bytes = await rootBundle.load('assets/images/home_hero.jpg');
      await (FontLoader(
        'Inter',
      )..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
      final icons = await File(
        '$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
      ).readAsBytes();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(ByteData.sublistView(icons)))).load();
      return bytes.buffer.asUint8List();
    }))!;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final appearance in AppAppearance.values) {
      AppColors.use(appearance);
      for (final entry in <String, Widget>{
        'home': const RootShell(),
        'saved': const SavedScreen(),
        'profile': const ProfileScreen(),
        'settings': const SettingsScreen(),
      }.entries) {
        SharedPreferences.setMockInitialValues({
          AppState.savedIdsKey: ['fixture'],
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
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/${appearance.name}-${entry.key}.png'),
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  }, skip: Platform.environment['PHOTOSPOT_GOLDENS'] != '1');
}
