import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'native.dart' if (dart.library.js_interop) 'browser.dart';

enum ConnectionResult {
  ready,
  browserReady,
  unavailable,
  wrongService,
  databaseUnavailable,
  securityUnavailable,
}

enum AdminView {
  security('auth/admin/security'),
  events('auth/admin/security/events'),
  users('admin/user-directory'),
  listings('admin/property-directory');

  const AdminView(this.path);
  final String path;
}

class DormoraApi {
  DormoraApi() {
    _cookieReady = configure(_client, cookies);
  }
  final cookies = SessionCookies();
  final _client = Dio(
    BaseOptions(
      baseUrl: 'http://localhost:8100',
      followRedirects: false,
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 6),
    ),
  );
  late final Future<bool?> Function() _cookieReady;

  Future<ConnectionResult> check() async {
    var failure = ConnectionResult.unavailable;
    try {
      final health = (await _client.get<dynamic>('/api/health')).data;
      if (health is! Map || health['service'] != 'Dormora API') {
        return ConnectionResult.wrongService;
      }
      if (health['status'] != 'healthy') return failure;
      failure = ConnectionResult.databaseUnavailable;
      final db = (await _client.get<dynamic>('/api/health/db')).data;
      if (db is! Map || db['status'] != 'connected') return failure;
      failure = ConnectionResult.securityUnavailable;
      final csrf = (await _client.get<dynamic>('/api/csrf')).data;
      final token = csrf is Map ? csrf['csrf_token'] : null;
      if (token is! String || token.trim().isEmpty) return failure;
      return switch (await _cookieReady()) {
        true => ConnectionResult.ready,
        false => failure,
        null => ConnectionResult.browserReady,
      };
    } on DioException {
      return failure;
    }
  }

  // The server waits for SMTP delivery before returning the OTP challenge.
  static Options authOptions(String path, String token) => Options(
    headers: {'X-CSRF-Token': token},
    receiveTimeout:
        {
          'login',
          'login/resend-otp',
          'register',
          'password-recovery/answer',
          'password/change',
          'password-recovery/resend-otp',
          'registration/resend',
        }.contains(path)
        ? const Duration(seconds: 60)
        : null,
  );

  Future<dynamic> auth(String path, Map<String, dynamic>? payload) async {
    if (path == 'me') return (await _client.get<dynamic>('/api/auth/me')).data;
    if (!{
      'login',
      'login/verify-otp',
      'login/resend-otp',
      'logout',
      'session/refresh',
      'password/change',
      'register',
      'registration/verify',
      'password-recovery/identify',
      'password-recovery/answer',
      'password-recovery/verify-otp',
      'password-recovery/resend-otp',
      'password-recovery/reset',
      'registration/resend',
    }.contains(path)) {
      throw ArgumentError.value(path);
    }
    final token = await _csrfToken();
    final response = await _client.post<dynamic>(
      '/api/auth/$path',
      data: payload,
      options: authOptions(path, token),
    );
    if (response.statusCode !=
        (path == 'login' || path == 'register' ? 202 : 200)) {
      throw DioException(
        requestOptions: response.requestOptions,
        response: response,
      );
    }
    return response.data;
  }

  Future<Map> dashboardSummary() => renterData('dashboard/summary');

  Future<Map> renterData(String path) async {
    if (!{
          'dashboard/summary',
          'tenancies/mine',
          'renter/discovery',
          'rental-inquiries/mine',
          'rent-records/mine',
        }.contains(path) &&
        !RegExp(
          r'^(renter/discovery/[1-9][0-9]*|rental-inquiries/[1-9][0-9]*/messages|rent-records/charges/[1-9][0-9]*/payments)$',
        ).hasMatch(path)) {
      throw ArgumentError.value(path);
    }
    final response = await _client.get<dynamic>('/api/$path');
    if (response.data is! Map) throw const FormatException();
    return response.data as Map;
  }

  Future<String> _csrfToken() async {
    final csrf = await _client.get<dynamic>('/api/csrf');
    final body = csrf.data;
    final token = body is Map ? body['csrf_token'] : null;
    if (token is! String || token.isEmpty || await _cookieReady() == false) {
      throw DioException(requestOptions: csrf.requestOptions);
    }
    return token;
  }

  Future<Map> searchDorms(String query) async {
    if (query.isEmpty) return renterData('renter/discovery');
    final response = await _client.get<dynamic>(
      '/api/renter/discovery',
      queryParameters: {'search': query, 'limit': 50},
    );
    if (response.data is! Map) throw const FormatException();
    return response.data as Map;
  }

  Future<Uint8List> dormPhoto(String url) async {
    // Rebuild a local path so listing data can never redirect the session.
    final path = Uri.parse(url).path;
    if (!RegExp(r'^/api/renter/discovery/photos/[a-zA-Z0-9_-]+[.][a-zA-Z0-9]+$')
        .hasMatch(path)) {
      throw const FormatException();
    }
    final response = await _client.get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data!);
  }

  Future<void> inquire(int propertyId, String message, String? moveIn) async {
    final token = await _csrfToken();
    final response = await _client.post<dynamic>(
      '/api/rental-inquiries',
      options: authOptions('rental-inquiries', token),
      data: {
        'property_id': propertyId,
        'message': message.trim().isEmpty ? null : message.trim(),
        'preferred_move_in_date': moveIn,
      },
    );
    if (response.statusCode != 201) throw const FormatException();
  }

  Future<Map> reply(int id, String text) async {
    final response = await _inquiryAction(id, 'messages', {
      'message_text': text.trim(),
    });
    final body = response.data;
    if (response.statusCode != 201 ||
        body is! Map ||
        body['inquiry_id'] != id ||
        body['message'] is! Map ||
        body['message']['message_text'] is! String) {
      throw const FormatException();
    }
    return body['message'] as Map;
  }

  Future<Map> ownerInquiries() async {
    final data = (await _client.get<dynamic>('/api/rental-inquiries/owner'))
        .data;
    if (data is! Map || data['inquiries'] is! List) {
      throw const FormatException();
    }
    return data;
  }

  Future<void> reviewInquiry(int id, String decision) async {
    if (!{'accepted', 'rejected'}.contains(decision)) {
      throw ArgumentError.value(decision);
    }
    final response = await _inquiryAction(id, 'review', {'decision': decision});
    final body = response.data;
    if (response.statusCode != 200 ||
        body is! Map ||
        body['id'] != id ||
        body['status'] != decision) {
      throw const FormatException();
    }
  }

  Future<void> withdraw(int id) async {
    final response = await _inquiryAction(id, 'withdraw', null);
    final body = response.data;
    if (response.statusCode != 200 ||
        body is! Map ||
        body['id'] != id ||
        body['status'] != 'withdrawn') {
      throw const FormatException();
    }
  }

  Future<Response<dynamic>> _inquiryAction(
    int id,
    String action,
    Map<String, String>? data,
  ) async {
    if (id <= 0) throw ArgumentError.value(id);
    final token = await _csrfToken();
    return _client.post<dynamic>(
      '/api/rental-inquiries/$id/$action',
      data: data,
      options: authOptions('rental-inquiries', token),
    );
  }

  Future<Map> adminData(AdminView view, Map<String, String> filters) async {
    final response = await _client.get<dynamic>(
      '/api/${view.path}',
      queryParameters: filters,
    );
    final data = response.data;
    if (data is! Map) throw const FormatException();
    return data;
  }

  Future<List<Map>> ownerRentRecords() async {
    final data = (await _client.get<dynamic>('/api/rent-records/owner')).data;
    return (data['records'] as List).cast<Map>().toList();
  }

  Future<List<Map>> chargePayments(int id) async {
    final data = await renterData('rent-records/charges/$id/payments');
    if (data['charge_id'] != id) throw const FormatException();
    return (data['payments'] as List).cast<Map>().toList();
  }

  Future<void> createCharge(int tenancy, String month) =>
      _postRent('charge', {'tenancy_id': tenancy, 'billing_month': month});

  Future<void> recordPayment(Map<String, dynamic> payment) =>
      _postRent('payment', payment);

  Future<void> _postRent(String kind, Map<String, dynamic> data) async {
    final token = await _csrfToken();
    final response = await _client.post<dynamic>(
      '/api/rent-records/${kind}s',
      data: data,
      options: authOptions('rent-records', token),
    );
    final row = response.data is Map ? response.data[kind] : null;
    final key = kind == 'charge' ? 'tenancy_id' : 'charge_id';
    if (response.statusCode != 201 ||
        row is! Map ||
        row['id'] is! int ||
        row[key] != data[key]) {
      throw const FormatException();
    }
  }

  Future<List<Map>> ownerTenancies() async {
    final body = (await _client.get<dynamic>('/api/tenancies/owner')).data;
    if (body is! Map || body['tenancies'] is! List) {
      throw const FormatException();
    }
    return (body['tenancies'] as List).cast<Map>().toList();
  }

  Future<void> assignTenant(Map<String, dynamic> terms) async {
    final token = await _csrfToken();
    final response = await _client.post<dynamic>(
      '/api/tenancies/assign',
      data: terms,
      options: authOptions('tenancies', token),
    );
    final row = response.data is Map ? response.data['tenancy'] : null;
    if (response.statusCode != 201 ||
        row is! Map ||
        row['status'] != 'active' ||
        row['inquiry_id'] != terms['inquiry_id']) {
      throw const FormatException();
    }
  }

  Future<void> endTenancy(int id) async {
    if (id <= 0) throw ArgumentError.value(id);
    final token = await _csrfToken();
    final response = await _client.post<dynamic>(
      '/api/tenancies/$id/end',
      data: <String, dynamic>{},
      options: authOptions('tenancies', token),
    );
    final row = response.data is Map ? response.data['tenancy'] : null;
    if (response.statusCode != 200 ||
        row is! Map ||
        row['status'] != 'ended' ||
        row['id'] != id) {
      throw const FormatException();
    }
  }

  Future<List<Map>> ownerProperties() async {
    final data = (await _client.get<dynamic>('/api/owner/properties')).data;
    if (data is! Map || data['properties'] is! List) {
      throw const FormatException();
    }
    return (data['properties'] as List).cast<Map>().toList();
  }

  Future<Uint8List> ownerPhoto(String url) async {
    final path = Uri.parse(url).path;
    if (!RegExp(r'^/api/owner/properties/photos/[a-f0-9]{32}\.(jpg|png|webp)$')
        .hasMatch(path)) {
      throw const FormatException();
    }
    final response = await _client.get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data!);
  }

  Future<void> saveProperty(
    int? id,
    Map<String, String> fields,
    List<MultipartFile> photos,
  ) async {
    final form = FormData.fromMap(fields);
    for (final photo in photos) {
      form.files.add(MapEntry('photos', photo));
    }
    await _propertyAction(id, form);
  }

  Future<void> publishProperty(int id) => _propertyAction(id, null);

  Future<void> _propertyAction(int? id, FormData? form) async {
    if (id != null && id <= 0) throw ArgumentError.value(id);
    final suffix = id == null
        ? ''
        : '/$id/${form == null ? "publish" : "edit"}';
    final token = await _csrfToken();
    final response = await _client.post<dynamic>(
      '/api/owner/properties$suffix',
      data: form,
      options: authOptions('properties', token).copyWith(
        sendTimeout: const Duration(seconds: 90),
        receiveTimeout: const Duration(seconds: 60),
      ),
    );
    final body = response.data;
    if (response.statusCode != (id == null ? 201 : 200) ||
        body is! Map ||
        body['id'] is! int ||
        (id != null && body['id'] != id) ||
        (id == null && body['status'] != 'draft') ||
        (form == null && body['status'] != 'published')) {
      throw const FormatException();
    }
  }

  void close() => _client.close(force: true);
}
