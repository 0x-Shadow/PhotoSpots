import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/services/photo_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PhotoPicker.channel, null);
    PhotoPicker.debugOverride = null;
    PhotoPicker.debugOverrideMulti = null;
  });

  test('returns the original bytes the native picker supplies', () async {
    final bytes = Uint8List.fromList([0xFF, 0xD8, 1, 2, 3]);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PhotoPicker.channel, (call) async {
      expect(call.method, 'pickOriginalImage');
      return bytes;
    });

    final result = await PhotoPicker.requestOriginalBytes();

    expect(result, isNotNull);
    expect(result!.bytes, bytes);
  });

  test('a cancelled pick is not treated as a missing platform picker', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PhotoPicker.channel, (call) async => null);

    final result = await PhotoPicker.requestOriginalBytes();

    expect(result, isNotNull);
    expect(result!.bytes, isNull);
  });

  test('a channel error degrades to null instead of throwing', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PhotoPicker.channel, (call) async {
      throw PlatformException(code: 'read-failed', message: 'nope');
    });

    expect(await PhotoPicker.requestOriginalBytes(), isNull);
  });

  test('an unavailable channel degrades to null instead of throwing', () async {
    expect(await PhotoPicker.requestOriginalBytes(), isNull);
  });

  test('multi returns list from native picker', () async {
    final bytes = Uint8List.fromList([0xFF, 0xD8, 1, 2, 3]);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PhotoPicker.channel, (call) async {
      expect(call.method, 'pickOriginalImages');
      return [bytes];
    });

    final result = await PhotoPicker.requestOriginalImages();

    expect(result, isNotNull);
    expect(result, [bytes]);
  });
}
