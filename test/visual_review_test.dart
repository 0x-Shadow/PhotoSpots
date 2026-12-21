import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/screens/profile_screen.dart';
import 'package:photospot/screens/root_shell.dart';
import 'package:photospot/screens/saved_screen.dart';
import 'package:photospot/screens/settings_screen.dart';
import 'package:photospot/screens/spot_detail_screen.dart';
import 'package:photospot/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

void main() {
  testWidgets('render reference screens in both appearances', (tester) async {
    final previousErrorHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      // Test HTTP clients cannot fetch map tiles.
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
    await tester.runAsync(() async {
      await (FontLoader(
        'Inter',
      )..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
      final flutterRoot = Platform.environment['FLUTTER_ROOT'];
      if (flutterRoot == null) return;
      final iconBytes = await File(
        '$flutterRoot/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
      ).readAsBytes();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(ByteData.sublistView(iconBytes)))).load();
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    final directory = Directory('build/shots')..createSync(recursive: true);
    for (final appearance in AppAppearance.values) {
      AppColors.use(appearance);
      for (final screen in <String, Widget>{
        'home': const RootShell(),
        'saved': const SavedScreen(),
        'profile': const ProfileScreen(),
        'settings': const SettingsScreen(),
        'detail': const SpotDetailScreen(spotId: 'senhora-monte'),
      }.entries) {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: testApp(home: screen.value, appearance: appearance),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        await tester.runAsync(
          () => precacheImage(
            const AssetImage('assets/images/home_hero.jpg'),
            key.currentContext!,
          ),
        );
        await tester.pump();
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('${directory.path}/${appearance.name}-${screen.key}.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  }, skip: Platform.environment['PHOTOSPOT_RENDER'] != '1');
}
