import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/data/spot_repository.dart';

void main() {
  test('UnconfiguredSpotRepository never serves fake data; it throws', () {
    const repo = UnconfiguredSpotRepository();

    expect(() => repo.fetchSpots(), throwsA(isA<AppException>()));
    expect(
      () => repo.fetchComments('spot-1'),
      throwsA(
        isA<AppException>().having(
          (e) => e.message,
          'message',
          contains('No backend configured'),
        ),
      ),
    );
  });
}
