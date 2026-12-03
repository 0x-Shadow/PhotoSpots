import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/data/spot_repository.dart';
import 'package:photospot/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AppState.spots returns a stable instance until data changes', () {
    final state = AppState(MockSpotRepository());
    final a = state.spots;
    expect(identical(a, state.spots), isTrue);
    expect(state.spotsVersion, isA<int>());
    // Derived lists must not force a rebuild of the base list.
    final ignored = state.savedSpots;
    expect(ignored, isEmpty);
    expect(identical(a, state.spots), isTrue);
  });

  test('spot list identity changes when spots change', () async {
    final state = AppState(MockSpotRepository());
    await state.load();
    final before = state.spots;
    final versionBefore = state.spotsVersion;
    // toggleSave mutates the save count of a spot, which is part of `spots`.
    await state.toggleSave(before.first);
    expect(state.spotsVersion, greaterThan(versionBefore));
    expect(identical(state.spots, before), isFalse);
  });
}
