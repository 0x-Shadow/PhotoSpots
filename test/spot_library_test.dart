import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:photospot/models/spot.dart';
import 'package:photospot/services/light_reminder.dart';
import 'package:photospot/services/offline_photos.dart';
import 'package:photospot/state/spot_library.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('lists, stamps and due reminders survive a reload', () async {
    SharedPreferences.setMockInitialValues({});
    final library = SpotLibrary();
    await library.load();
    expect(await library.createList(' Coast '), isTrue);
    expect(await library.createList('coast'), isFalse);
    await library.setMembership('Coast', 'spot', true);
    await library.toggleVisited('spot');
    final now = DateTime(2026, 12, 21, 12);
    await library.setReminder('spot', now);
    library.collectDue(now);
    expect(library.inbox.single.spotId, 'spot');
    library.collectDue(now);
    expect(library.inbox, hasLength(1));
    final restored = SpotLibrary();
    await restored.load();
    expect(restored.idsIn('Coast'), contains('spot'));
    expect(restored.visited('spot'), isTrue);
    expect(restored.inbox.single.spotId, 'spot');
    await restored.deleteList('Coast');
    expect(restored.listNames, isEmpty);
    library.dispose();
    restored.dispose();
  });

  test('next light window is in the future', () {
    const spot = Spot(
      id: 'lisbon',
      title: 'Lisbon',
      location: LatLng(38.72, -9.14),
      photos: [],
    );
    final now = DateTime(2026, 6, 21, 12);
    expect(nextGoldenHour(spot, now)!.isAfter(now), isTrue);
    const polar = Spot(
      id: 'polar',
      title: 'Polar',
      location: LatLng(90, 0),
      photos: [],
    );
    expect(nextGoldenHour(polar, now), isNull);
  });

  test('saved cover can be downloaded and removed', () async {
    final temp = await Directory.systemTemp.createTemp('photospot-test-');
    addTearDown(() => temp.delete(recursive: true));
    await OfflinePhotos.initialize(directory: temp);
    const photo = SpotPhoto(id: 'cover', url: 'https://example.com/cover.jpg');
    final client = MockClient((_) async => http.Response.bytes([1, 2, 3], 200));
    addTearDown(client.close);
    await OfflinePhotos.download(photo, client: client);
    expect(await OfflinePhotos.fileFor(photo.url)!.readAsBytes(), [1, 2, 3]);
    await OfflinePhotos.remove(photo.url);
    expect(OfflinePhotos.fileFor(photo.url), isNull);
  });
}
