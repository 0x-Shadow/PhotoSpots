import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/screens/submit_screen.dart';
import 'package:photospot/services/photo_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => PhotoPicker.debugOverrideMulti = null);

  testWidgets('composer keeps the selected photo when moving between steps', (
    tester,
  ) async {
    final photo = File('test/fixtures/panorama.png').readAsBytesSync();
    PhotoPicker.debugOverrideMulti = () async => [photo];
    await tester.pumpWidget(testApp(home: const SubmitScreen()));
    await tester.pump();
    expect(find.text('Choose your photos'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('composer_primary')))
          .onPressed,
      isNull,
    );

    await tester.tap(find.text('Add photos'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Continue to location'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Place the pin'), findsOneWidget);

    await tester.tap(find.text('Confirm location'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Describe the spot'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous step').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Place the pin'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
