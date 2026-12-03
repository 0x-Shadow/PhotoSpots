import 'dart:typed_data';

/// Pixel dimensions read from an image header.
class ImageDimensions {
  const ImageDimensions({required this.width, required this.height});

  final int width;
  final int height;

  double get aspectRatio => height == 0 ? 0 : width / height;

  @override
  String toString() => '${width}x$height';
}

/// Reads width/height from the bytes of a JPEG, PNG, or WebP image.
///
/// Pure Dart and dependency-free: the picker hands us the original bytes, so
/// reading four header bytes is cheaper than decoding a multi-megapixel photo
/// just to learn its shape. Anything unreadable returns `null`.
ImageDimensions? readImageDimensions(Uint8List bytes) {
  if (bytes.length < 16) return null;
  if (bytes[0] == 0xFF && bytes[1] == 0xD8) {
    return _readJpeg(bytes);
  }
  if (_isPng(bytes)) return _readPng(bytes);
  if (_isWebp(bytes)) return _readWebp(bytes);
  return null;
}

/// True for an equirectangular / stitched panorama: clearly wider than tall
/// and large enough to look around in.
bool isLikelyPanorama(ImageDimensions? dimensions) =>
    dimensions != null &&
    dimensions.width >= 1400 &&
    dimensions.aspectRatio >= 1.8;

bool _isPng(Uint8List bytes) =>
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47;

bool _isWebp(Uint8List bytes) =>
    bytes[0] == 0x52 && // R
    bytes[1] == 0x49 && // I
    bytes[2] == 0x46 && // F
    bytes[3] == 0x46 && // F
    bytes[8] == 0x57 && // W
    bytes[9] == 0x45 && // E
    bytes[10] == 0x42 && // B
    bytes[11] == 0x50; // P

ImageDimensions? _readPng(Uint8List bytes) {
  // 8-byte signature, 4-byte length, 'IHDR', then width/height.
  if (bytes.length < 24) return null;
  if (bytes[12] != 0x49 || bytes[13] != 0x48 || bytes[14] != 0x44) {
    return null;
  }
  final width = _u32be(bytes, 16);
  final height = _u32be(bytes, 20);
  if (width <= 0 || height <= 0) return null;
  return ImageDimensions(width: width, height: height);
}

ImageDimensions? _readJpeg(Uint8List bytes) {
  var offset = 2;
  while (offset + 4 <= bytes.length) {
    if (bytes[offset] != 0xFF) {
      offset++;
      continue;
    }
    final marker = bytes[offset + 1];
    // Standalone markers carry no length.
    if (marker == 0xD8 ||
        marker == 0x01 ||
        (marker >= 0xD0 && marker <= 0xD7) ||
        marker == 0xFF) {
      offset += 2;
      continue;
    }
    if (marker == 0xDA || marker == 0xD9) return null;
    final length = _u16be(bytes, offset + 2);
    if (length < 2) return null;
    // SOF0..SOF15 except DHT (C4), JPG (C8), DAC (CC) carry the frame size.
    final isStartOfFrame =
        marker >= 0xC0 && marker <= 0xCF && marker != 0xC4 && marker != 0xC8 && marker != 0xCC;
    if (isStartOfFrame) {
      if (offset + 9 > bytes.length) return null;
      final height = _u16be(bytes, offset + 5);
      final width = _u16be(bytes, offset + 7);
      if (width <= 0 || height <= 0) return null;
      return ImageDimensions(width: width, height: height);
    }
    offset += 2 + length;
  }
  return null;
}

ImageDimensions? _readWebp(Uint8List bytes) {
  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final fourcc = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final length = _u32le(bytes, offset + 4);
    final dataStart = offset + 8;
    if (length < 0 || dataStart + length > bytes.length) return null;
    switch (fourcc) {
      case 'VP8X':
        // 1 byte flags, 3 reserved, then 3-byte width-1 and height-1.
        if (length < 10 || dataStart + 10 > bytes.length) return null;
        final width = _u24le(bytes, dataStart + 4) + 1;
        final height = _u24le(bytes, dataStart + 7) + 1;
        if (width <= 0 || height <= 0) return null;
        return ImageDimensions(width: width, height: height);
      case 'VP8 ':
        if (length < 10 || dataStart + 10 > bytes.length) return null;
        // Start code 9D 01 2A then 14-bit width followed by height.
        if (bytes[dataStart + 3] != 0x9D ||
            bytes[dataStart + 4] != 0x01 ||
            bytes[dataStart + 5] != 0x2A) {
          return null;
        }
        final width = _u16le(bytes, dataStart + 6) & 0x3FFF;
        final height = _u16le(bytes, dataStart + 8) & 0x3FFF;
        if (width <= 0 || height <= 0) return null;
        return ImageDimensions(width: width, height: height);
      case 'VP8L':
        if (length < 5 || dataStart + 5 > bytes.length) return null;
        if (bytes[dataStart] != 0x2F) return null;
        final b1 = bytes[dataStart + 1];
        final b2 = bytes[dataStart + 2];
        final b3 = bytes[dataStart + 3];
        final b4 = bytes[dataStart + 4];
        final width = 1 + ((b1 | (b2 << 8)) & 0x3FFF);
        final height = 1 + (((b2 >> 6) | (b3 << 2) | (b4 << 10)) & 0x3FFF);
        return ImageDimensions(width: width, height: height);
    }
    offset = dataStart + length + (length.isOdd ? 1 : 0);
  }
  return null;
}

int _u16be(Uint8List bytes, int offset) =>
    (bytes[offset] << 8) | bytes[offset + 1];

int _u16le(Uint8List bytes, int offset) =>
    bytes[offset] | (bytes[offset + 1] << 8);

int _u24le(Uint8List bytes, int offset) =>
    bytes[offset] | (bytes[offset + 1] << 8) | (bytes[offset + 2] << 16);

int _u32be(Uint8List bytes, int offset) =>
    (bytes[offset] << 24) |
    (bytes[offset + 1] << 16) |
    (bytes[offset + 2] << 8) |
    bytes[offset + 3];

int _u32le(Uint8List bytes, int offset) =>
    bytes[offset] |
    (bytes[offset + 1] << 8) |
    (bytes[offset + 2] << 16) |
    (bytes[offset + 3] << 24);
