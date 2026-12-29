import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:dio/dio.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';

class SessionCookies {
  final jar = CookieJar();
  static const store = FlutterSecureStorage();
  static const key = 'dormora-auth-session-dev';
  final origin = Uri.parse('http://localhost:8100/');

  Future<bool> restore() async {
    final raw = await store.read(key: key);
    if (raw == null) return false;
    final record = jsonDecode(raw);
    final until = DateTime.parse(record['until']);
    if (!until.isAfter(DateTime.now())) {
      await clear();
      return false;
    }
    await jar.saveFromResponse(origin, [
      Cookie(key, record['value'])
        ..httpOnly = true
        ..path = '/'
        ..expires = until.toUtc(),
    ]);
    return true;
  }

  Future<void> save(DateTime until) async {
    final cookie = (await jar.loadForRequest(origin))
        .singleWhere((c) => c.name == key && c.httpOnly);
    await store.write(
      key: key,
      value: jsonEncode({
        'value': cookie.value,
        'until': until.toUtc().toIso8601String(),
      }),
    );
  }

  Future<void> clear() async {
    await jar.deleteAll();
    await store.delete(key: key);
  }
}

Future<bool> Function() configure(Dio client, SessionCookies cookies) {
  // Local development origin shared with the embedded CAPTCHA document.
  client.options.headers['Origin'] = 'http://localhost:5173';
  final jar = cookies.jar;
  client.interceptors.add(CookieManager(jar));
  return () async {
    final cookies = await jar.loadForRequest(
      Uri.parse('${client.options.baseUrl}/api/auth/login'),
    );
    return cookies.any(
      (c) => c.name == 'dormora-csrf-dev' && c.httpOnly && c.value.isNotEmpty,
    );
  };
}
