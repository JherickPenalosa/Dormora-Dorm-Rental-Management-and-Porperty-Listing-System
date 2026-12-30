import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';
import 'package:mobile/core/dormora_mark.dart';
import 'package:mobile/features/auth/auth_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  Future<void> open(WidgetTester t, Size size) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    t.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({'dark': false});
    await t.pumpWidget(Dormora(await SharedPreferences.getInstance()));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String text) async {
    final f = find.text(text);
    await Scrollable.ensureVisible(t.element(f), alignment: .5);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('Public screens share contours and hide them in high contrast', (
    t,
  ) async {
    await open(t, const Size(375, 812));
    final contours = find.image(
      const ExactAssetImage('assets/images/auth-contours.png', scale: 3),
    );
    expect(contours, findsOneWidget);
    await tap(t, 'Privacy Notice');
    expect(contours, findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, 'Log In');
    expect(contours, findsOneWidget);
    await t.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(highContrast: true),
          child: AuthBackground(child: SizedBox()),
        ),
      ),
    );
    expect(contours, findsNothing);
  });

  testWidgets(
    'Owner profile survives theme change and validation on narrow screens',
    (t) async {
      await open(t, const Size(320, 640));
      expect(find.byType(DormoraMark), findsOneWidget);
      await tap(t, 'Create Account');
      expect(find.byType(DormoraWordmark), findsOneWidget);
      await tap(t, 'Property Owner');
      await tap(t, 'Continue');
      expect(find.text('Step 2 of 5'), findsOneWidget);
      expect(find.text('Property details'), findsOneWidget);
      await t.enterText(
        find.byKey(const ValueKey('first_name')).last,
        'Example',
      );
      await t.tap(find.byTooltip('Use dark theme'));
      await t.pumpAndSettle();
      expect(find.text('Example'), findsOneWidget);
      await tap(t, 'Continue');
      expect(find.text('Required'), findsWidgets);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, 'Renter');
      await tap(t, 'Continue');
      expect(find.text('Rental preferences'), findsOneWidget);
      expect(find.text('Property details'), findsNothing);
    },
  );
  testWidgets(
    'Landscape login retains input and masking with keyboard and theme changes',
    (t) async {
      await open(t, const Size(740, 360));
      await tap(t, 'Log In');
      await t.enterText(find.byType(TextField).first, 'Example');
      t.view.viewInsets = const FakeViewPadding(bottom: 150);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Use dark theme'));
      await t.pumpAndSettle();
      expect(find.text('Example'), findsOneWidget);
      expect(
        t.widget<TextField>(find.byType(TextField).last).obscureText,
        isTrue,
      );
      await tap(t, 'Log In');
      expect(find.textContaining('Enter your username'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
