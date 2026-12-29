import 'package:dio/dio.dart';
import 'package:dio/browser.dart';

class SessionCookies {
  Future<bool> restore() async => true;
  Future<void> save(DateTime until) async {}
  Future<void> clear() async {}
}

Future<bool?> Function() configure(Dio client, SessionCookies cookies) {
  client.httpClientAdapter = BrowserHttpClientAdapter()..withCredentials = true;
  // The browser manages HttpOnly cookies and does not expose them to Dart.
  return () async => null;
}
