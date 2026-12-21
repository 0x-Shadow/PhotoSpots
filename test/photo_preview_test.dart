import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/models/spot.dart';
import 'package:photospot/screens/photo_preview_screen.dart';
import 'package:photospot/widgets/photo_360_viewer.dart';

void main() {
  testWidgets(
    'manual panorama switches the renderer and keeps gallery navigation',
    (tester) async {
      final bytes = File('test/fixtures/panorama.png').readAsBytesSync();
      await tester.pumpWidget(
        MaterialApp(
          home: PhotoPreviewScreen(
            initialIndex: 0,
            photos: [
              SpotPhoto(id: 'one', url: '', bytes: bytes),
              SpotPhoto(id: 'two', url: '', bytes: bytes),
            ],
          ),
        ),
      );
      await tester.tap(find.text('View as 360'));
      await tester.pump();
      expect(find.byType(Photo360Viewer), findsOneWidget);
      await tester.tap(find.byTooltip('Next photo'));
      await tester.pump();
      expect(find.text('2 of 2'), findsOneWidget);
      expect(find.byType(Photo360Viewer), findsNothing);
    },
  );
}
