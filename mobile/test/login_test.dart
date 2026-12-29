import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/api.dart';
import 'package:mobile/core/network/login_api.dart';
import 'package:mobile/features/auth/login.dart';

class Responses extends DormoraApi {
  final replies = <String, dynamic>{};
  @override
  Future<dynamic> auth(String path, Map<String, dynamic>? payload) async {
    final reply = replies[path];
    if (reply is Exception) throw reply;
    return reply;
  }
}

void main() {
  test('Only email delivery requests get the longer response deadline', () {
    for (final path in ['login', 'login/resend-otp']) {
      final options = DormoraApi.authOptions(path, 'test');
      expect(options.receiveTimeout, const Duration(seconds: 60));
      expect(options.headers?['X-CSRF-Token'], 'test');
    }
    expect(
      DormoraApi.authOptions('login/verify-otp', 'test').receiveTimeout,
      isNull,
    );
  });
  test('Delivery timeout is distinct from rejected credentials', () async {
    final api = Responses();
    addTearDown(api.close);
    final service = LoginApi(api);
    final req = RequestOptions(path: '/api/auth/login');
    api.replies['login'] = DioException(
      requestOptions: req,
      type: DioExceptionType.receiveTimeout,
    );
    await expectLater(
      service.login('sample', 'sample', 'test'),
      throwsA(
        isA<AuthFailure>()
            .having((e) => e.credentialsRejected, 'rejected', false)
            .having((e) => e.retry, 'retry', 60),
      ),
    );
    api.replies['login'] = DioException(
      requestOptions: req,
      response: Response(requestOptions: req, statusCode: 401),
    );
    await expectLater(
      service.login('sample', 'sample', 'test'),
      throwsA(
        isA<AuthFailure>().having(
          (e) => e.credentialsRejected,
          'rejected',
          true,
        ),
      ),
    );
  });

  testWidgets('Login requires both inputs and masks the password', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Login()));
    expect(
      tester.widget<TextField>(find.byType(TextField).last).obscureText,
      isTrue,
    );
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField).last).obscureText,
      isFalse,
    );
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter your username'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  test('OTP requires a separate unexpired session', () async {
    final api = Responses();
    addTearDown(api.close);
    final service = LoginApi(api);
    api.replies['login'] = {'verification_required': true};
    api.replies['login/verify-otp'] = {'authenticated': true};
    await service.login('sample', 'example', 'test');
    await service.verify('123456');
    await expectLater(service.me(), throwsA(isA<AuthFailure>()));
    final record = {
      'authenticated': true,
      'username': 'sample',
      'role': 'renter',
      'expires_at': '2020-01-01T00:00:00Z',
    };
    api.replies['me'] = record;
    await expectLater(service.me(), throwsA(isA<AuthFailure>()));
    record['expires_at'] = DateTime.now()
        .add(const Duration(minutes: 10))
        .toIso8601String();
    expect((await service.me()).role, 'renter');
  });
  test('Rate limit retains server retry seconds', () async {
    final api = Responses();
    addTearDown(api.close);
    final request = RequestOptions(path: '/api/auth/login');
    api.replies['login'] = DioException(
      requestOptions: request,
      response: Response(
        requestOptions: request,
        statusCode: 429,
        headers: Headers.fromMap({
          'retry-after': ['45'],
        }),
      ),
    );
    await expectLater(
      LoginApi(api).login('sample', 'example', 'test'),
      throwsA(isA<AuthFailure>().having((e) => e.retry, 'seconds', 45)),
    );
  });
}
