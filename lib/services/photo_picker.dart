import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// One picked photo: its original bytes and, when the platform could read one,
/// the position the photo was taken at.
///
/// The coordinates come from Android's MediaStore, which is a fallback for
/// files whose EXIF block the picker redacted. Dart reads EXIF first and only
/// uses these when the file itself carries no GPS.
@immutable
class PickedPhoto {
  const PickedPhoto({required this.bytes, this.latitude, this.longitude});

  final Uint8List bytes;
  final double? latitude;
  final double? longitude;

  bool get hasLocation => latitude != null && longitude != null;
}

/// The bytes of a photo the user picked, plus whether the native picker handled
/// the request at all.
///
/// `bytes == null` with `handled == true` means the user cancelled. `null`
/// result from [PhotoPicker.requestOriginalBytes] means the platform has no
/// native picker, and the caller should fall back to `image_picker`.
@immutable
class OriginalPhotoBytes {
  const OriginalPhotoBytes({this.bytes, this.latitude, this.longitude});

  final Uint8List? bytes;
  final double? latitude;
  final double? longitude;
}

/// Reads the photo the user picked, preferring original (unredacted) bytes on
/// Android so EXIF GPS survives the trip.
///
/// Android's system Photo Picker zeroes EXIF GPS before returning a preview
/// unless the app reads the original media with `ACCESS_MEDIA_LOCATION` and
/// `MediaStore.setRequireOriginal`. `image_picker` cannot do that, so the
/// native picker in `MainActivity` does it and hands the bytes back over a
/// method channel, together with the coordinates MediaStore holds for the
/// file. When that channel is unavailable (iOS, tests, a plain Flutter host)
/// the normal `image_picker` path is used.
class PhotoPicker {
  PhotoPicker._();

  @visibleForTesting
  static const MethodChannel channel = MethodChannel(
    'photospot/photo_location',
  );

  /// Test seam: replaces the platform picker entirely. Set to `null` to use
  /// the real device picker again.
  @visibleForTesting
  static Future<Uint8List?> Function(ImageSource source)? debugOverride;

  /// Test seam for multi-image picks.
  @visibleForTesting
  static Future<List<Uint8List>?> Function()? debugOverrideMulti;

  /// Picks a photo and returns its bytes, or `null` when the user cancelled.
  ///
  /// Never throws for an unavailable or failing native channel: a broken
  /// platform picker degrades to `image_picker` and, if that fails too, to the
  /// no-photo flow.
  static Future<Uint8List?> pickBytes(ImageSource source) async {
    final picked = await pickPhotos(source);
    if (picked == null) return null;
    return picked.isEmpty ? null : picked.first.bytes;
  }

  /// Picks one or more photos and returns their bytes plus any position the
  /// platform knows for them.
  ///
  /// `null` means the platform has no native picker and the caller should use
  /// `image_picker`; an empty list means the user cancelled.
  static Future<List<PickedPhoto>?> pickPhotos(ImageSource source) async {
    if (source == ImageSource.camera) return null;

    final overrideMulti = debugOverrideMulti;
    if (overrideMulti != null) {
      final bytes = await overrideMulti();
      if (bytes == null) return null;
      return bytes.map((b) => PickedPhoto(bytes: b)).toList();
    }

    final override = debugOverride;
    if (override != null) {
      final single = await override(source);
      if (single == null) return const <PickedPhoto>[];
      return <PickedPhoto>[PickedPhoto(bytes: single)];
    }

    if (defaultTargetPlatform != TargetPlatform.android) return null;
    final photos = await _requestOriginalPhotos();
    if (photos == null) return null;
    return photos;
  }

  /// Picks multiple photos on Android using the native original-bytes picker.
  ///
  /// Returns `null` when the platform has no such picker or it failed, so the
  /// caller can fall back to `image_picker`. An empty list means the user
  /// cancelled.
  static Future<List<Uint8List>?> pickMultiBytes() async {
    final photos = await pickPhotos(ImageSource.gallery);
    if (photos == null) return null;
    return photos.map((photo) => photo.bytes).toList();
  }

  /// Asks the native Android picker for the original image bytes.
  ///
  /// Returns `null` when the platform has no such picker or it failed, so the
  /// caller can fall back. A cancelled pick is `OriginalPhotoBytes(bytes: null)`.
  @visibleForTesting
  static Future<OriginalPhotoBytes?> requestOriginalBytes() async {
    try {
      final raw = await channel.invokeMethod<Object?>('pickOriginalImage');
      if (raw == null) return const OriginalPhotoBytes();
      final photo = _parse(raw);
      return OriginalPhotoBytes(
        bytes: photo.bytes,
        latitude: photo.latitude,
        longitude: photo.longitude,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Asks the native Android picker for the original bytes of every selected
  /// photo.
  ///
  /// Returns `null` when the platform has no such picker or it failed. An
  /// empty list means the user cancelled.
  @visibleForTesting
  static Future<List<Uint8List>?> requestOriginalImages() async {
    final photos = await _requestOriginalPhotos();
    if (photos == null) return null;
    return photos.map((photo) => photo.bytes).toList();
  }

  /// Same pick as [requestOriginalImages], keeping the positions the platform
  /// attached to each photo.
  static Future<List<PickedPhoto>?> _requestOriginalPhotos() async {
    try {
      final result = await channel.invokeMethod<List<dynamic>>(
        'pickOriginalImages',
      );
      if (result == null) return const <PickedPhoto>[];
      return result.map(_parse).toList();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Reads one item off the channel. Older builds of `MainActivity` return the
  /// raw bytes; current ones return a map of bytes plus MediaStore coordinates.
  static PickedPhoto _parse(Object? raw) {
    if (raw is Uint8List) return PickedPhoto(bytes: raw);
    if (raw is Map) {
      final bytes = raw['bytes'];
      return PickedPhoto(
        bytes: bytes is Uint8List
            ? bytes
            : Uint8List.fromList((bytes as List).cast<int>()),
        latitude: (raw['lat'] as num?)?.toDouble(),
        longitude: (raw['lng'] as num?)?.toDouble(),
      );
    }
    throw FormatException('Unexpected photo payload: ${raw.runtimeType}');
  }
}
