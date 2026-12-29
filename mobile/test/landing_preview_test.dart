import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  for (final size in [const Size(740, 360), const Size(320, 640)]) {
    testWidgets('Privacy reading and theme at $size with enlarged text', (
      t,
    ) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      t.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({'dark': false});
      final prefs = await SharedPreferences.getInstance();
      // Keep the cached asset future within this widget test's clock.
      rootBundle.evict('assets/privacy.json');
      await t.pumpWidget(Dormora(prefs));
      await t.pumpAndSettle();
      Future<void> tap(String label) async {
        final f = find.text(label);
        await Scrollable.ensureVisible(t.element(f), alignment: 0.5);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('Privacy Notice');
      expect(find.byType(ExpansionTile), findsNWidgets(8));
      await tap('08. Privacy contact');
      expect(find.byType(SelectableText), findsOneWidget);
      await t.tap(find.byTooltip('Use dark theme'));
      await t.pumpAndSettle();
      expect(prefs.getBool('dark'), isTrue);
      expect(find.byType(SelectableText), findsOneWidget);
      await tap('Back to top');
      expect(
        t
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        0,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Log In'), findsOneWidget);
    });
  }
}
