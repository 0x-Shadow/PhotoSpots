import 'dart:typed_data';

/// Container formats the app accepts for upload.
enum ImageContainer { jpeg, png, webp, heic, unknown }

/// Detects photo container format and whether a photo is a spherical 360°
/// (equirectangular) capture — the format DJI Mini 4K, Insta360 and DJI 360
/// cameras write.
///
/// Detection uses two independent signals so it never misses a real 360 photo:
///
/// 1. **XMP `GPano:ProjectionType`** — Insta360, DJI 360 and most 360 cameras
///    write this XMP tag (`equirectangular` / `spherical`). This is the most
///    reliable signal and works on raw (uncompressed) bytes.
/// 2. **Equirectangular aspect ratio** — width:height near 2:1 read from the
///    JPEG SOF frame header without decoding the full image.
///
/// Detection is dependency-free and never throws so a bad file simply isn't
/// treated as 360.
class PhotoFormat {
  PhotoFormat._();

  /// The container format of [bytes], or [ImageContainer.unknown] when it
  /// can't be determined from the magic header.
  static ImageContainer formatOf(Uint8List bytes) {
    if (bytes.length < 12) return ImageContainer.unknown;
    // JPEG: FF D8 FF
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return ImageContainer.jpeg;
    }
    // PNG: 89 50 4E 47 ...
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return ImageContainer.png;
    }
    // WebP: "RIFF"...."WEBP"
    if (bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return ImageContainer.webp;
    }
    // HEIC/HEIF: ...."ftyp"
    if (bytes[4] == 0x66 &&
        bytes[5] == 0x74 &&
        bytes[6] == 0x79 &&
        bytes[7] == 0x70) {
      return ImageContainer.heic;
    }
    return ImageContainer.unknown;
  }

  /// Whether [bytes] look like a spherical 360° equirectangular photo.
  ///
  /// Reads raw bytes (before compression strips metadata) so XMP GPano tags
  /// written by DJI/Insta360 cameras are still visible. Call this on the
  /// original picked bytes, not on compressed/uploaded bytes.
  static bool is360Equirectangular(Uint8List bytes) {
    // 1. XMP GPano signal — most reliable for DJI/Insta360/GoPro 360 cameras.
    if (_xmpSignals360(bytes)) return true;

    // 2. Aspect-ratio signal. A full equirectangular capture is 2:1, and a
    // real capture is wide: a 2:1 crop of an ordinary photo must not pass.
    final dims = _dimensions(bytes);
    if (dims == null || dims.height <= 0) return false;
    final ratio = dims.width / dims.height;
    return ratio >= 1.9 && ratio <= 2.1 && dims.width >= 3000;
  }

  /// The 2:1 shape of a spherical photo, with no metadata involved.
  ///
  /// Used by the picker preview to offer a "view as 360" switch when a camera
  /// saved the sphere without XMP tags (some DJI exports and every screenshot
  /// of a panorama lose them).
  static bool looksEquirectangular(Uint8List bytes) {
    final dims = _dimensions(bytes);
    if (dims == null || dims.height <= 0) return false;
    final ratio = dims.width / dims.height;
    return ratio >= 1.9 && ratio <= 2.1 && dims.width >= 2000;
  }

  /// Image size for JPEG and PNG, without decoding pixels.
  static Size? _dimensions(Uint8List bytes) {
    final container = formatOf(bytes);
    if (container == ImageContainer.jpeg) return _jpegDimensions(bytes);
    if (container == ImageContainer.png) return _pngDimensions(bytes);
    return null;
  }

  /// Reads width/height from the PNG IHDR chunk (always the first chunk).
  static Size? _pngDimensions(Uint8List bytes) {
    if (bytes.length < 24) return null;
    if (bytes[12] != 0x49 ||
        bytes[13] != 0x48 ||
        bytes[14] != 0x44 ||
        bytes[15] != 0x52) {
      return null;
    }
    final width = _u32Big(bytes, 16);
    final height = _u32Big(bytes, 20);
    if (width <= 0 || height <= 0) return null;
    return Size(width.toDouble(), height.toDouble());
  }

  /// Scans the buffer for an XMP packet containing
  /// `GPano:ProjectionType="equirectangular"` or `...="spherical"`.
  /// XMP lives near the start of the file even in large photos, so a
  /// 2 MB window keeps the scan cheap.
  /// Scans the XMP packet for any of the tags 360 cameras actually write.
  ///
  /// DJI writes `GPano:ProjectionType`, Insta360 often writes
  /// `XMP-GPano:ProjectionType`, and GoPro adds `UsePanoramaViewer`. Reading
  /// all of them means one vendor's firmware cannot hide a spherical photo.
  static bool _xmpSignals360(Uint8List bytes) {
    // XMP normally lives in the first APP1 segment, but consumer cameras put
    // it in a trailing packet too, and some phone exports place it after a
    // large embedded preview. Scan the whole file when it is small enough;
    // otherwise scan both ends, which covers every camera we have seen.
    const wholeFileCap = 24 << 20;
    if (bytes.length <= wholeFileCap) {
      return _textSignals360(
        String.fromCharCodes(bytes).toLowerCase(),
      );
    }
    const window = 8 << 20;
    final head = String.fromCharCodes(bytes.sublist(0, window)).toLowerCase();
    if (_textSignals360(head)) return true;
    final tail = String.fromCharCodes(
      bytes.sublist(bytes.length - window),
    ).toLowerCase();
    return _textSignals360(tail);
  }

  static bool _textSignals360(String text) {
    // Every vendor spells the projection differently; the word itself is the
    // signal, the namespace is not.
    if (text.contains('equirectangular')) return true;
    if (text.contains('usepanoramaviewer="true"')) return true;
    if (text.contains('projectiontype="spherical"')) return true;
    if (!text.contains('gpano')) return false;
    return text.contains('spherical');
  }

  /// Reads JPEG dimensions from the SOF0/SOF2 frame header without decoding
  /// the image. Returns null when the layout is unexpected.
  static Size? _jpegDimensions(Uint8List bytes) {
    var offset = 2;
    while (offset + 8 <= bytes.length) {
      if (bytes[offset] != 0xFF) {
        offset++;
        continue;
      }
      final marker = bytes[offset + 1];
      // Standalone markers carry no length payload.
      if (marker == 0xD8 ||
          marker == 0x01 ||
          (marker >= 0xD0 && marker <= 0xD7) ||
          marker == 0xFF) {
        offset += 2;
        continue;
      }
      // Start of scan / end of image: no more frame headers.
      if (marker == 0xDA || marker == 0xD9) break;
      final length = _u16Big(bytes, offset + 2);
      final segmentEnd = offset + 2 + length;
      if (length < 2 || segmentEnd > bytes.length) break;

      // SOF0 (baseline) / SOF2 (progressive) frame header.
      if (marker == 0xC0 || marker == 0xC2) {
        if (segmentEnd - offset < 7) break;
        final precision = bytes[offset + 4];
        if (precision == 0 || precision > 16) break;
        final height = _u16Big(bytes, offset + 5);
        final width = _u16Big(bytes, offset + 7);
        return Size(width.toDouble(), height.toDouble());
      }
      offset = segmentEnd;
    }
    return null;
  }

  static int _u16Big(Uint8List bytes, int offset) =>
      (bytes[offset] << 8) | bytes[offset + 1];

  static int _u32Big(Uint8List bytes, int offset) =>
      (bytes[offset] << 24) |
      (bytes[offset + 1] << 16) |
      (bytes[offset + 2] << 8) |
      bytes[offset + 3];
}

/// Lightweight dimension carrier so photo_format stays dependency-free.
class Size {
  final double width;
  final double height;
  const Size(this.width, this.height);
}
