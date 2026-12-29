import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/api.dart';
import 'package:mobile/features/auth/recovery.dart';

class RecoveryFake extends DormoraApi {
  final calls = <String>[];
  @override
  Future<dynamic> auth(String path, Map<String, dynamic>? payload) async {
    calls.add(path);
    if (path == 'password-recovery/identify') {
      expect(payload?['captcha_token'], 'test');
      return {
        'questions': [
          {'question_id': 1, 'question_text': 'First pet?'},
        ],
      };
    }
    if (path == 'password-recovery/answer') {
      expect(payload?['question_id'], 1);
    }
    if (payload?['otp'] == '111111') {
      final req = RequestOptions(path: path);
      throw DioException(
        requestOptions: req,
        response: Response(requestOptions: req, statusCode: 401),
      );
    }
    if (path == 'password-recovery/reset') {
      expect(payload?['new_password'], 'TestExample42!');
    }
    return {'message': 'ok'};
  }
}

void main() {
  testWidgets('Recovery requires verified code before resetting', (t) async {
    final fake = RecoveryFake();
    await t.pumpWidget(
      MaterialApp(
        home: Recovery(
          api: fake,
          now: t.binding.clock.now,
          challenge: (_) async => 'test',
        ),
      ),
    );
    Future<void> tap(String label) async {
      final f = find.text(label).last;
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump();
    }

    final inputs = find.byType(EditableText);
    await t.enterText(inputs, 'Example');
    await tap('Continue');
    await t.tap(find.byType(DropdownButtonFormField<int>));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.pump();
    await tap('First pet?');
    await t.enterText(inputs.first, 'Kitty');
    await t.enterText(inputs.last, 'Kitty');
    await tap('Send email code');
    expect(find.textContaining('Resend in'), findsOneWidget);
    await t.pump(const Duration(seconds: 61));
    await tap('Resend code');
    await t.enterText(inputs, '111111');
    await tap('Verify code');
    expect(find.textContaining('Check the latest code'), findsOneWidget);
    await t.enterText(inputs, '222222');
    await tap('Verify code');
    await t.enterText(inputs.first, 'TestExample42!');
    await t.enterText(inputs.last, 'TestExample42!');
    await tap('Reset password');
    expect(find.text('Password reset'), findsOneWidget);
    expect(
      fake.calls,
      [
        'identify',
        'answer',
        'resend-otp',
        'verify-otp',
        'verify-otp',
        'reset',
      ].map((s) => 'password-recovery/$s'),
    );
  });
}
