import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/auth/auth_layout.dart';
import 'package:mobile/features/auth/captcha_screen.dart';
import 'package:mobile/features/auth/otp_input.dart';
import 'package:mobile/features/auth/recovery.dart';

void main() {
  for (final size in [const Size(320, 640), const Size(740, 360)]) {
    testWidgets('CAPTCHA keeps full available width at $size', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      t.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      const frame = Key('provider');
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: const CaptchaScreen(child: SizedBox.expand(key: frame)),
        ),
      );
      final area = t.getSize(find.byKey(frame));
      expect(area.width, size.width);
      expect(area.height, greaterThan(150));
      expect(find.text('Security check'), findsOneWidget);
    });
  }
  testWidgets('Cancelling CAPTCHA keeps the recovery username and progress', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: Recovery(
          challenge: (context) => Navigator.push<String>(
            context,
            MaterialPageRoute(
              builder: (_) => const CaptchaScreen(child: SizedBox.expand()),
            ),
          ),
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'Example');
    await t.ensureVisible(find.text('Continue'));
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(find.text('Security check'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Example'), findsOneWidget);
    expect(find.text('Step 1 of 4'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Email verification stays usable with a narrow keyboard viewport',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(t.view.reset);
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: const AuthHeader(),
            body: AuthFormSurface(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const AuthStatusHeader(
                      'Verify your email',
                      icon: Icons.mark_email_unread_outlined,
                    ),
                    OtpInput(controller: controller, enabled: true),
                    const ResendCodeButton(seconds: 15, onPressed: null),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await t.pump();
      await t.enterText(find.byType(EditableText), '012345');
      await t.pump(const Duration(milliseconds: 500));
      expect(controller.text, '012345');
      expect(find.text('Resend in 15s'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
