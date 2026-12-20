import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/services/photo_format.dart';
import 'package:photospot/theme/app_theme.dart';
import 'package:photospot/utils/light_state.dart';
import 'package:photospot/widgets/photo_360_viewer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('light engine', () {
    test('afternoon in Lisbon is daylight, not golden hour', () {
      final now = LightEngine.now(
        latitude: 38.7223,
        longitude: -9.1393,
        at: DateTime(2026, 6, 21, 15, 0),
      );
      expect(now.phase, LightPhase.daylight);
      expect(now.untilLabel, isNot('now'));
    });

    test('the sun is up at noon and down after midnight', () {
      final noon = LightEngine.sunElevation(
        latitude: 38.7223,
        longitude: -9.1393,
        at: DateTime(2026, 6, 21, 12, 0),
      );
      final night = LightEngine.sunElevation(
        latitude: 38.7223,
        longitude: -9.1393,
        at: DateTime(2026, 6, 21, 1, 0),
      );
      expect(noon, greaterThan(40));
      expect(night, lessThan(0));
    });

    test('sun azimuth runs east in the morning and west in the evening', () {
      final morning = LightEngine.sunAzimuth(
        latitude: 38.7223,
        longitude: -9.1393,
        at: DateTime(2026, 6, 21, 9, 0),
      );
      final evening = LightEngine.sunAzimuth(
        latitude: 38.7223,
        longitude: -9.1393,
        at: DateTime(2026, 6, 21, 18, 0),
      );
      expect(morning, lessThan(150));
      expect(evening, greaterThan(230));
    });

    test('every phase has a name and advice', () {
      for (final phase in LightPhase.values) {
        final now = LightNow(phase: phase, nextChange: null, nextLabel: '');
        expect(now.phaseLabel, isNotEmpty);
        expect(now.advice, isNotEmpty);
      }
    });
  });

  group('360 detection', () {
    test('reads a GPano packet near the end of the file', () {
      final bytes = Uint8List.fromList([
        ..._jpegHeader(8192, 4096),
        ...'<x:xmpmeta>GPano:ProjectionType="equirectangular"</x:xmpmeta>'
            .codeUnits,
      ]);
      expect(PhotoFormat.is360Equirectangular(bytes), isTrue);
    });

    test('accepts Insta360 spherical tags', () {
      final bytes = Uint8List.fromList(
        'XMP-GPano ProjectionType="spherical"'.codeUnits,
      );
      expect(PhotoFormat.is360Equirectangular(bytes), isTrue);
    });

    test('a plain 3:2 photo is not 360', () {
      final bytes = Uint8List.fromList(_jpegHeader(6000, 4000));
      expect(PhotoFormat.is360Equirectangular(bytes), isFalse);
    });

    test('a 2:1 photo below panorama resolution is not 360', () {
      final bytes = Uint8List.fromList(_jpegHeader(1600, 800));
      expect(PhotoFormat.is360Equirectangular(bytes), isFalse);
    });

    test('a 2:1 PNG panorama is 360', () {
      final bytes = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52,
        0, 0, 0x20, 0, 0, 0, 0x10, 0,
        8, 6, 0, 0, 0, 0, 0,
      ]);
      expect(PhotoFormat.is360Equirectangular(bytes), isTrue);
    });

    test('a 2:1 crop of a normal photo is not 360', () {
      final bytes = Uint8List.fromList(_jpegHeader(2000, 1000));
      expect(PhotoFormat.is360Equirectangular(bytes), isFalse);
    });
  });

  testWidgets('the 360 viewer renders a photo without throwing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Photo360Viewer(image: _TestImage(), width: 320, height: 240),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(Photo360Viewer), const Offset(60, -20));
    await tester.pump();
    expect(tester.takeException(), isNull);

    // Dispose the viewer so no stream or timer outlives the test.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

/// A fake 2:1 photo provider, so the viewer's painter runs without a file.
class _TestImage extends ImageProvider<_TestImage> {
  @override
  Future<_TestImage> obtainKey(ImageConfiguration configuration) async =>
      this;

  @override
  ImageStreamCompleter loadImage(_TestImage key, ImageDecoderCallback decode) {
    return OneFrameImageStreamCompleter(_frame());
  }

  Future<ImageInfo> _frame() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 160, 80),
      Paint()..color = const Color(0xFF336699),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(160, 80);
    return ImageInfo(image: image);
  }
}

List<int> _jpegHeader(int width, int height) => [
  0xFF, 0xD8, 0xFF, 0xE0, 0, 16,
  ...'JFIF'.codeUnits, 0, 1, 1, 0, 0, 1, 0, 1, 0, 0,
  0xFF, 0xC0, 0, 17, 8,
  (height >> 8) & 0xFF, height & 0xFF,
  (width >> 8) & 0xFF, width & 0xFF,
  3, 1, 0x22, 0, 2, 0x11, 1, 3, 0x11, 1,
];
