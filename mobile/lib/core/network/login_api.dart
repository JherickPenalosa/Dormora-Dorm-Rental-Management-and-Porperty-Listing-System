import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message, [this.retry = 0])
    : credentialsRejected = false;
  const AuthFailure.credentials()
    : message = 'Invalid username or password.',
      retry = 0,
      credentialsRejected = true;
  final bool credentialsRejected;
  final String message;
  final int retry;
}

class SessionExpired extends AuthFailure {
  const SessionExpired() : super('Session expired. Log in again.');
}

class Identity {
  Identity(this.name, this.role, this.until);
  final String name, role;
  final DateTime until;
}

class LoginApi {
  LoginApi(this.api);
  final DormoraApi api;
  Future<Map> request(String path, [Map<String, dynamic>? payload]) async {
    if (!kDebugMode || (kIsWeb && Uri.base.origin != 'http://localhost:5173')) {
      throw const AuthFailure(
        'Use the local debug app. For Chrome, open localhost:5173.',
      );
    }
    try {
      final result = await api.auth(path, payload);
      return result is Map ? result : {};
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (path == 'password/change') {
        if (status == 401) throw const SessionExpired();
        final body = e.response?.data;
        final detail = body is Map ? body['detail'] : null;
        if (status == 400 || status == 422) {
          throw AuthFailure(
            status == 400 &&
                    detail is String &&
                    detail.isNotEmpty &&
                    detail.length <= 180
                ? detail
                : 'Check your current password and new password requirements.',
          );
        }
        if (status == 429) {
          throw const AuthFailure(
            'Too many attempts. Please wait before trying again.',
          );
        }
        if (status == 403 || status == 404) {
          throw const AuthFailure(
            'Password change unavailable. Check your session.',
          );
        }
        rethrow;
      }
      if (status == 401 && (path == 'me' || path == 'session/refresh')) {
        throw const SessionExpired();
      }
      if (path.startsWith('password-recovery/')) {
        final seconds =
            int.tryParse(e.response?.headers.value('retry-after') ?? '') ?? 60;
        final body = e.response?.data;
        final detail = body is Map ? body['detail'] : null;
        if (status == 400 &&
            path.endsWith('/reset') &&
            detail is String &&
            detail.length <= 180) {
          throw AuthFailure(detail);
        }
        throw AuthFailure(switch (status) {
          429 => 'Too many attempts. Please wait.',
          401 =>
            path.endsWith('/verify-otp')
                ? 'Check the latest code or restart recovery if it expired.'
                : 'Recovery details could not be verified. Check your entries or start over.',
          400 || 422 => 'Check your entries and try again.',
          403 => 'Security check failed. Start recovery again.',
          404 ||
          503 => 'Password recovery is unavailable. Check the local server.',
          _ => switch (path.split('/').last) {
            'reset' => 'Reset unconfirmed. Try signing in with your new password before retrying.',
            'answer' || 'resend-otp' =>
              'Delivery unconfirmed. Check your inbox before trying again.',
            _ => 'Request unconfirmed. Check your connection and the Dormora server.',
          },
        }, status == 429 ? seconds.clamp(1, 86400) : 0);
      }
      if (path.startsWith('reg')) {
        final wait =
            int.tryParse(e.response?.headers.value('retry-after') ?? '') ?? 0;
        throw AuthFailure(switch (status) {
          409 => 'An account detail is already in use. Check your ID, email and username.',
          422 => 'Check your profile, credentials and recovery answers.',
          429 => 'Too many requests. Please wait before trying again.',
          403 => 'Security check expired. Please try again.',
          400 =>
            path == 'register'
                ? 'Registration was rejected. Review your details and retry CAPTCHA.'
                : 'Invalid or expired verification code.',
          404 => 'No pending registration was found.',
          _ =>
            path == 'register'
                ? 'Registration could not be confirmed. Check your inbox before trying again.'
                : 'Could not confirm the request. Check your connection and inbox.',
        }, wait);
      }
      if (status == 401 && path == 'login') {
        throw const AuthFailure.credentials();
      }
      if (e.type == DioExceptionType.receiveTimeout &&
          e.requestOptions.path != '/api/csrf') {
        throw AuthFailure(switch (path) {
          'login' => 'The server took too long to confirm email delivery. A code may arrive. Wait a minute, then sign in again for a new code.',
          'login/resend-otp' => 'Delivery was not confirmed. Check your inbox for the newest code before requesting another.',
          _ => 'The server took too long to respond. Check your connection.',
        }, path.startsWith('login') && path != 'login/verify-otp' ? 60 : 0);
      }
      final wait =
          int.tryParse(e.response?.headers.value('retry-after') ?? '') ?? 0;
      throw AuthFailure(switch (status) {
        401 =>
          'Code or session invalid or expired. Try again or restart login.',
        429 => 'Sign-in temporarily restricted. Please wait before retrying.',
        503 => 'Sign-in services are temporarily unavailable. Please try again later.',
        403 => 'Security check rejected. Restart sign-in and complete CAPTCHA again.',
        400 || 422 => 'Check your details and try again.',
        _ => 'Could not complete the request. Check your connection and the Dormora server.',
      }, wait);
    }
  }

  Future<void> login(String id, String password, String token) async {
    final result = await request('login', {
      'identifier': id.trim(),
      'password': password,
      'captchaToken': token,
    });
    if (result['verification_required'] != true) {
      throw const AuthFailure('Could not start verification.');
    }
  }

  Future<void> verify(String code) async {
    if ((await request('login/verify-otp', {'code': code}))['authenticated'] !=
        true) {
      throw const AuthFailure('Could not verify code.');
    }
  }

  Future<Identity?> restore() async {
    if (!kDebugMode || !await api.cookies.restore()) return null;
    return me();
  }

  Future<Identity> renew() async {
    final result = await request('session/refresh');
    if (result['authenticated'] != true) throw const SessionExpired();
    return me();
  }

  Future<void> logout() async {
    final body = await request('logout');
    if (body['authenticated'] != false) {
      throw const AuthFailure('Sign-out could not be confirmed.');
    }
    await forget();
  }

  Future<void> forget() async {
    try {
      await api.cookies.clear();
    } on Exception {
      // Invalidated server sessions cannot pass the next /me check.
    }
  }

  Future<Identity> me() async {
    final data = await request('me');
    final expiry = DateTime.tryParse(data['expires_at']?.toString() ?? '');
    final name = data['username'], role = data['role'];
    if (data['authenticated'] != true ||
        name is! String ||
        name.trim().isEmpty ||
        !['admin', 'renter', 'property_owner'].contains(role) ||
        expiry == null ||
        !expiry.isAfter(DateTime.now())) {
      throw const SessionExpired();
    }
    return Identity(name, role as String, expiry);
  }
}
