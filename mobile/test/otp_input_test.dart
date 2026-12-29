import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/auth/otp_input.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Six email code cells on narrow phones in $brightness', (
      tester,
    ) async {
      final code = TextEditingController();
      addTearDown(code.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Scaffold(
            body: SizedBox(
              width: 272,
              child: OtpInput(controller: code, enabled: true),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(find.byType(EditableText), '01 2-34567');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(code.text, '012345');
      for (final digit in '012345'.split('')) {
        expect(find.text(digit), findsOneWidget);
      }
      code.clear();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('1'), findsNothing);
    });
  }
}
