import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Landing, theme, account previews and privacy fit narrow phones',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({'dark': false});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(Dormora(prefs));
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        final target = find.text(label);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> back() async {
        await tester.pageBack();
        await tester.pumpAndSettle();
      }

      await tester.tap(find.byTooltip('Use dark theme'));
      await tester.pumpAndSettle();
      expect(prefs.getBool('dark'), true);
      await tap('Log In');
      await tap('Forgot password?');
      expect(find.text('Forgot your password?'), findsOneWidget);
      await back();
      await back();
      await tap('Create Account');
      await tap('Property Owner');
      await back();
      await tap('Privacy Notice');
      await tap('01. Overview');
      expect(find.byType(SelectableText), findsOneWidget);
    },
  );
}
