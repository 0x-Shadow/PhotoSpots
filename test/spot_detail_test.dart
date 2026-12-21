import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/screens/spot_detail_screen.dart';
import 'package:photospot/widgets/glass.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpDetail(WidgetTester tester) async {
    await tester.pumpWidget(
      testApp(home: const SpotDetailScreen(spotId: 'senhora-monte')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('detail shows a mini map, sticky share and honest facts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpDetail(tester);

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('View on map'), findsOneWidget);
    expect(
      find.textContaining('Highest viewpoint in Alfama'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Share this spot'), findsWidgets);

    final bar = find.byKey(const ValueKey('sticky_bar'));
    expect(bar, findsOneWidget);
    expect(find.descendant(of: bar, matching: find.byIcon(Icons.arrow_back_rounded)),
        findsOneWidget);
    expect(
      find.descendant(of: bar, matching: find.byIcon(Icons.ios_share_rounded)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: bar, matching: find.byType(GlassPanel)),
      findsOneWidget,
      reason: 'the sticky bar always has photography behind it — it must blur',
    );
    expect(tester.widget<AnimatedOpacity>(bar).opacity, 0.0);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();

    expect(tester.widget<AnimatedOpacity>(bar).opacity, 1.0);
    expect(tester.takeException(), isNull);
  });
}
