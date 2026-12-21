import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/screens/auth_screen.dart';
import 'package:photospot/screens/onboarding_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('guide advances through all steps and finishes', (tester) async {
    var done = false;
    await tester.pumpWidget(
      testApp(home: OnboardingScreen(onDone: () => done = true)),
    );
    await tester.pump();
    expect(find.text('Explore the map'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Catch the light'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Share your view'), findsOneWidget);
    await tester.tap(find.text('Explore'));
    expect(done, isTrue);
  });

  testWidgets('account modes preserve email and reveal name field', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(home: const AuthScreen()));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('auth_email')),
      'test@example.com',
    );
    await tester.tap(find.text('Create account').first);
    await tester.pump();
    expect(find.byKey(const ValueKey('auth_name')), findsOneWidget);
    final email = tester.widget<TextFormField>(
      find.byKey(const ValueKey('auth_email')),
    );
    expect(email.controller!.text, 'test@example.com');
    await tester.ensureVisible(find.byTooltip('Show password'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const ValueKey('auth_password')),
              matching: find.byType(TextField),
            ),
          )
          .obscureText,
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });
}
