// Throwaway tooling: emit a decodable JPEG carrying EXIF GPS for the
// on-device publish-flow reproduction (Task 0). The EXIF/TIFF layout mirrors
// test/photo_metadata_test.dart:_jpegWithGps; the image bytes come from a real
// repo JPEG so Android's gallery can decode and thumbnail the file.
//
// Usage (from the repo root):
//   dart run tool/generate_gps_jpeg.dart [output-path] [base-jpeg-path]
//
// Defaults: /tmp/opencode/gps.jpg, assets/images/home_hero.jpg, 38.7223/-9.1393.
// Generated binaries are NOT committed — only this source file is.

import 'dart:io';
import 'dart:typed_data';

const double latitude = 38.7223;
const double longitude = -9.1393;

/// Degrees/minutes/seconds (seconds in hundredths) for a coordinate.
List<double> _dms(double decimalDegrees) {
  final absolute = decimalDegrees.abs();
  final degrees = absolute.floorToDouble();
  final minutesFloat = (absolute - degrees) * 60;
  final minutes = minutesFloat.floorToDouble();
  final seconds = (minutesFloat - minutes) * 60;
  return [degrees, minutes, (seconds * 100).roundToDouble() / 100];
}

Uint8List _exifApp1() {
  final lat = _dms(latitude);
  final lng = _dms(longitude);
  final latRef = latitude < 0 ? 'S' : 'N';
  final lngRef = longitude < 0 ? 'W' : 'E';

  final tiff = <int>[];
  void u16(int value) => tiff.addAll([value & 0xFF, (value >> 8) & 0xFF]);
  void u32(int value) => tiff.addAll([
    value & 0xFF,
    (value >> 8) & 0xFF,
    (value >> 16) & 0xFF,
    (value >> 24) & 0xFF,
  ]);
  void rational(double whole) {
    u32((whole * 100).round());
    u32(100);
  }

  // Little-endian TIFF header, IFD0 at offset 8.
  tiff.addAll([0x49, 0x49, 0x2A, 0x00, 0x08, 0x00, 0x00, 0x00]);

  // IFD0: one GPS-IFD pointer entry.
  u16(1);
  u16(0x8825);
  u16(4); // LONG
  u32(1);
  u32(26); // GPS IFD starts after IFD0's 18 bytes.
  u32(0);

  // GPS IFD: four entries followed by the rational payload.
  u16(4);
  u16(0x0001); // GPSLatitudeRef
  u16(2); // ASCII
  u32(2);
  tiff.addAll([latRef.codeUnitAt(0), 0, 0, 0]);

  u16(0x0002); // GPSLatitude
  u16(5); // RATIONAL
  u32(3);
  u32(80);

  u16(0x0003); // GPSLongitudeRef
  u16(2);
  u32(2);
  tiff.addAll([lngRef.codeUnitAt(0), 0, 0, 0]);

  u16(0x0004); // GPSLongitude
  u16(5);
  u32(3);
  u32(104);

  u32(0); // no next IFD

  rational(lat[0]);
  rational(lat[1]);
  rational(lat[2]);
  rational(lng[0]);
  rational(lng[1]);
  rational(lng[2]);

  final exif = <int>[0x45, 0x78, 0x69, 0x66, 0, 0, ...tiff];
  final segmentLength = exif.length + 2;
  return Uint8List.fromList([
    0xFF,
    0xE1,
    (segmentLength >> 8) & 0xFF,
    segmentLength & 0xFF,
    ...exif,
  ]);
}

void main(List<String> args) {
  final output = args.isEmpty ? '/tmp/opencode/gps.jpg' : args[0];
  final basePath = args.length < 2 ? 'assets/images/home_hero.jpg' : args[1];
  final base = File(basePath).readAsBytesSync();
  if (base.length < 4 || base[0] != 0xFF || base[1] != 0xD8) {
    throw StateError('$basePath is not a JPEG');
  }
  final bytes = <int>[
    ...base.sublist(0, 2), // SOI
    ..._exifApp1(),
    ...base.sublist(2), // original headers, scan and EOI
  ];
  File(output).writeAsBytesSync(bytes);
  stdout.writeln(
    'Wrote $output (${bytes.length} bytes) with GPS $latitude, $longitude',
  );
}
