import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/services/image_dimensions.dart';

Uint8List _jpeg(int width, int height) {
  // APP0 (JFIF) then SOF0, then EOI. Enough for a header reader.
  return Uint8List.fromList([
    0xFF, 0xD8,
    0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, 0x01,
    0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00,
    0xFF, 0xC0, 0x00, 0x11, 0x08,
    (height >> 8) & 0xFF, height & 0xFF,
    (width >> 8) & 0xFF, width & 0xFF,
    0x03, 0x01, 0x22, 0x00, 0x02, 0x11, 0x01, 0x03, 0x11, 0x01,
    0xFF, 0xD9,
  ]);
}

Uint8List _png(int width, int height) {
  final bytes = <int>[
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    0x00, 0x00, 0x00, 0x0D,
    0x49, 0x48, 0x44, 0x52,
    (width >> 24) & 0xFF, (width >> 16) & 0xFF, (width >> 8) & 0xFF, width & 0xFF,
    (height >> 24) & 0xFF, (height >> 16) & 0xFF, (height >> 8) & 0xFF, height & 0xFF,
    0x08, 0x02, 0x00, 0x00, 0x00, 0x00,
  ];
  return Uint8List.fromList(bytes);
}

Uint8List _webpVp8x(int width, int height) {
  List<int> u24(int v) => [v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF];
  return Uint8List.fromList([
    0x52, 0x49, 0x46, 0x46, // RIFF
    0x00, 0x00, 0x00, 0x00,
    0x57, 0x45, 0x42, 0x50, // WEBP
    0x56, 0x50, 0x38, 0x58, // VP8X
    0x0A, 0x00, 0x00, 0x00,
    0x00, 0x00, 0x00, 0x00,
    ...u24(width - 1),
    ...u24(height - 1),
  ]);
}

void main() {
  test('reads JPEG SOF dimensions', () {
    final dimensions = readImageDimensions(_jpeg(3200, 1600));
    expect(dimensions?.width, 3200);
    expect(dimensions?.height, 1600);
  });

  test('reads PNG IHDR dimensions', () {
    final dimensions = readImageDimensions(_png(1920, 1080));
    expect(dimensions?.width, 1920);
    expect(dimensions?.height, 1080);
  });

  test('reads WebP VP8X canvas dimensions', () {
    final dimensions = readImageDimensions(_webpVp8x(4000, 2000));
    expect(dimensions?.width, 4000);
    expect(dimensions?.height, 2000);
  });

  test('returns null for a truncated buffer', () {
    final bytes = _jpeg(3200, 1600);
    expect(readImageDimensions(Uint8List.sublistView(bytes, 0, 12)), isNull);
    expect(readImageDimensions(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test('panorama predicate respects ratio and minimum width', () {
    expect(isLikelyPanorama(readImageDimensions(_jpeg(3200, 1600))), isTrue);
    expect(isLikelyPanorama(readImageDimensions(_png(1920, 1080))), isFalse);
    expect(isLikelyPanorama(readImageDimensions(_webpVp8x(1750, 1000))), isFalse);
    // Wide enough ratio but too small to be a real stitched panorama.
    expect(isLikelyPanorama(readImageDimensions(_jpeg(1200, 600))), isFalse);
    expect(isLikelyPanorama(null), isFalse);
  });
}
