import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// The bytes of a photo the user picked, plus whether the native picker handled
/// the request at all.
///
/// `bytes == null` with `handled == true` means the user cancelled. `null`
/// result from [PhotoPicker.requestOriginalBytes] means the platform has no
/// native picker, and the caller should fall back to `image_picker`.
@immutable
class OriginalPhotoBytes {
  const OriginalPhotoBytes({this.bytes});

  final Uint8List? bytes;
}

/// Reads the photo the user picked, preferring original (unredacted) bytes on
/// Android so EXIF GPS survives the trip.
///
/// Android's system Photo Picker zeroes EXIF GPS before returning a preview
/// unless the app reads the original media with `ACCESS_MEDIA_LOCATION` and
/// `MediaStore.setRequireOriginal`. `image_picker` cannot do that, so the
/// native picker in `MainActivity` does it and hands the bytes back over a
/// method channel. When that channel is unavailable (iOS, tests, a plain
/// Flutter host) the normal `image_picker` path is used.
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
    final override = debugOverride;
    if (override != null) return override(source);

    if (source == ImageSource.gallery && defaultTargetPlatform == TargetPlatform.android) {
      final original = await requestOriginalBytes();
      if (original != null) return original.bytes;
    }

    final picked = await ImagePicker().pickImage(
      source: source,
      // iOS honors this; on Android it is a no-op and the native path above
      // is what preserves GPS.
      requestFullMetadata: true,
    );
    if (picked == null) return null;
    return picked.readAsBytes();
  }

  /// Picks multiple photos on Android using the native original-bytes picker.
  ///
  /// Returns `null` when the platform has no such picker or it failed, so the
  /// caller can fall back to `image_picker`. An empty list means the user
  /// cancelled.
  static Future<List<Uint8List>?> pickMultiBytes() async {
    final overrideMulti = debugOverrideMulti;
    if (overrideMulti != null) return overrideMulti();

    final override = debugOverride;
    if (override != null) {
      final single = await override(ImageSource.gallery);
      if (single == null) return <Uint8List>[];
      return <Uint8List>[single];
    }

    if (defaultTargetPlatform != TargetPlatform.android) return null;
    return requestOriginalImages();
  }

  /// Asks the native Android picker for the original image bytes.
  ///
  /// Returns `null` when the platform has no such picker or it failed, so the
  /// caller can fall back. A cancelled pick is `OriginalPhotoBytes(bytes: null)`.
  @visibleForTesting
  static Future<OriginalPhotoBytes?> requestOriginalBytes() async {
    try {
      final bytes = await channel.invokeMethod<Uint8List>('pickOriginalImage');
      return OriginalPhotoBytes(bytes: bytes);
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
    try {
      final result = await channel.invokeMethod<List<dynamic>>('pickOriginalImages');
      if (result == null) return <Uint8List>[];
      return result
          .map((e) => e is Uint8List ? e : Uint8List.fromList((e as List).cast<int>()))
          .toList();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }
}
