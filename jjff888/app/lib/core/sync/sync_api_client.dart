import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const String khazaenApiBaseUrl = String.fromEnvironment(
  'KHAZAEN_API_BASE_URL',
  defaultValue: '',
);

class AuthSession {
  const AuthSession({
    required this.userId,
    required this.email,
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
    this.role = 'user',
    this.emailVerified = false,
  });

  final String userId;
  final String email;
  final String accessToken;
  final String refreshToken;
  final int expiresIn;
  final String role;
  final bool emailVerified;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final userId = json['user_id'];
    final email = json['email'];
    final accessToken = json['access_token'];
    final refreshToken = json['refresh_token'];
    final expiresIn = json['expires_in'];
    final role = json['role'];
    final emailVerified = json['email_verified'];
    if (userId is! String || userId.trim().isEmpty ||
        email is! String || email.trim().isEmpty ||
        accessToken is! String || accessToken.isEmpty ||
        refreshToken is! String || refreshToken.isEmpty ||
        expiresIn is! num || expiresIn <= 0) {
      throw const SyncApiException('بيانات الجلسة المستلمة من الخادم غير مكتملة.');
    }
    return AuthSession(
      userId: userId,
      email: email,
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresIn: expiresIn.toInt(),
      role: role is String && {'user', 'editor', 'admin'}.contains(role) ? role : 'user',
      emailVerified: emailVerified is bool ? emailVerified : false,
    );
  }
}

class SyncApiException implements Exception {
  const SyncApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class SecureSessionStore {
  SecureSessionStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const _accessKey = 'khazaen.sync.access_token';
  static const _refreshKey = 'khazaen.sync.refresh_token';
  static const _userIdKey = 'khazaen.sync.user_id';
  static const _emailKey = 'khazaen.sync.email';
  static const _roleKey = 'khazaen.sync.role';
  static const _verifiedKey = 'khazaen.sync.email_verified';

  final FlutterSecureStorage _storage;

  Future<String?> accessToken() => _storage.read(key: _accessKey);
  Future<String?> refreshToken() => _storage.read(key: _refreshKey);
  Future<String?> userId() => _storage.read(key: _userIdKey);
  Future<String?> email() => _storage.read(key: _emailKey);
  Future<String?> role() => _storage.read(key: _roleKey);
  Future<bool> emailVerified() async => (await _storage.read(key: _verifiedKey)) == 'true';

  Future<bool> hasSession() async => (await accessToken())?.isNotEmpty ?? false;

  Future<void> save(AuthSession session) async {
    try {
      await _storage.write(key: _accessKey, value: session.accessToken);
      await _storage.write(key: _refreshKey, value: session.refreshToken);
      await _storage.write(key: _userIdKey, value: session.userId);
      await _storage.write(key: _emailKey, value: session.email);
      await _storage.write(key: _roleKey, value: session.role);
      await _storage.write(key: _verifiedKey, value: session.emailVerified.toString());
    } on Object {
      // Do not leave a partial credential set that could look like a valid session.
      await clear();
      rethrow;
    }
  }

  Future<void> clear() async {
    Object? firstError;
    for (final key in [_accessKey, _refreshKey, _userIdKey, _emailKey, _roleKey, _verifiedKey]) {
      try {
        await _storage.delete(key: key);
      } on Object catch (error) {
        firstError ??= error;
      }
    }
    if (firstError != null) throw StateError('تعذر مسح جميع بيانات الجلسة الآمنة: $firstError');
  }
}

class SyncApiClient {
  SyncApiClient({
    String baseUrl = khazaenApiBaseUrl,
    Dio? dio,
    SecureSessionStore? sessionStore,
  })  : _baseUrl = _normalizeBaseUrl(baseUrl),
        _dio = dio ?? Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 20),
          sendTimeout: const Duration(seconds: 20),
          headers: const {'Accept': 'application/json'},
        )),
        sessionStore = sessionStore ?? SecureSessionStore();

  final String _baseUrl;
  final Dio _dio;
  final SecureSessionStore sessionStore;
  Future<void>? _refreshInFlight;

  static String _normalizeBaseUrl(String value) => value.trim().replaceFirst(RegExp(r'/+$'), '');

  bool get isConfigured {
    final uri = Uri.tryParse(_baseUrl);
    if (uri == null || !uri.hasAuthority || uri.userInfo.isNotEmpty ||
        uri.query.isNotEmpty || uri.fragment.isNotEmpty || uri.host.isEmpty) {
      return false;
    }
    if (uri.scheme == 'https') return true;
    return uri.scheme == 'http' &&
        const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host);
  }

  String get configurationMessage {
    if (_baseUrl.isEmpty) return 'لم يتم إعداد عنوان الخادم. أضف KHAZAEN_API_BASE_URL عند بناء التطبيق.';
    if (!isConfigured) return 'عنوان الخادم يجب أن يستخدم HTTPS، ويُسمح بـ HTTP فقط على localhost أثناء التطوير.';
    return 'الخادم مضبوط';
  }

  Future<AuthSession?> register({required String email, required String password}) =>
      _authenticate('/api/v1/auth/register', email: email, password: password, allowVerificationPending: true);

  Future<AuthSession> login({required String email, required String password}) async {
    final session = await _authenticate('/api/v1/auth/login', email: email, password: password);
    if (session == null) throw const SyncApiException('يتطلب تسجيل الدخول التحقق من البريد الإلكتروني.');
    return session;
  }

  Future<AuthSession?> _authenticate(
    String path, {
    required String email,
    required String password,
    bool allowVerificationPending = false,
  }) async {
    _ensureConfigured();
    try {
      final response = await _dio.post<Object?>(
        '$_baseUrl$path',
        data: {'email': email.trim(), 'password': password},
        options: Options(contentType: Headers.jsonContentType),
      );
      final responseMap = _asJsonMap(response.data);
      if (allowVerificationPending && response.statusCode == 202 &&
          responseMap['status'] == 'verification_required') {
        return null;
      }
      final session = AuthSession.fromJson(responseMap);
      await sessionStore.save(session);
      return session;
    } on DioException catch (error) {
      throw _toApiException(error);
    } on Object catch (error) {
      if (error is SyncApiException) rethrow;
      throw SyncApiException('تعذر إكمال تسجيل الدخول: $error');
    }
  }

  Future<void> verifyEmail(String token) async {
    _ensureConfigured();
    try {
      await _dio.post<Object?>(
        '$_baseUrl/api/v1/auth/verify-email',
        data: {'token': token.trim()},
        options: Options(contentType: Headers.jsonContentType),
      );
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<void> resendVerification(String email) async {
    _ensureConfigured();
    try {
      await _dio.post<Object?>(
        '$_baseUrl/api/v1/auth/resend-verification',
        data: {'email': email.trim()},
        options: Options(contentType: Headers.jsonContentType),
      );
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<void> requestPasswordReset(String email) async {
    _ensureConfigured();
    try {
      await _dio.post<Object?>(
        '$_baseUrl/api/v1/auth/forgot-password',
        data: {'email': email.trim()},
        options: Options(contentType: Headers.jsonContentType),
      );
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<void> resetPassword({required String token, required String newPassword}) async {
    _ensureConfigured();
    try {
      await _dio.post<Object?>(
        '$_baseUrl/api/v1/auth/reset-password',
        data: {'token': token.trim(), 'new_password': newPassword},
        options: Options(contentType: Headers.jsonContentType),
      );
      await sessionStore.clear();
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<Map<String, dynamic>> exportAccount() =>
      authorizedGet('/api/v1/account/export');

  Future<void> deleteAccount({required String password}) async {
    await _authorizedRequest(
      '/api/v1/account/me',
      method: 'DELETE',
      data: {'password': password, 'confirmation': 'DELETE MY ACCOUNT'},
    );
    await sessionStore.clear();
  }

  Future<List<Map<String, dynamic>>> fetchAdminUsers({int limit = 50, int offset = 0}) =>
      authorizedGetList('/api/v1/admin/users', queryParameters: {'limit': limit, 'offset': offset});

  Future<List<Map<String, dynamic>>> fetchEditorialItems({String? status}) =>
      authorizedGetList('/api/v1/editorial/items', queryParameters: {
        if (status != null) 'status': status,
        'limit': 100,
      });

  /// Approved religious content is a public catalogue. It is deliberately fetched
  /// without the personal-account bearer token and contains no synchronized user data.
  Future<Map<String, dynamic>> fetchEditorialDeliveryStatus() async {
    _ensureConfigured();
    try {
      final response = await _dio.get<Object?>('$_baseUrl/api/v1/editorial/delivery/status');
      return _asJsonMap(response.data);
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<Map<String, dynamic>> fetchEditorialDeliveryChanges({
    required int afterCursor,
    int limit = 5,
  }) async {
    _ensureConfigured();
    if (afterCursor < 0 || limit < 1 || limit > 5) {
      throw ArgumentError('Invalid content delivery cursor or page size.');
    }
    try {
      final response = await _dio.get<Object?>(
        '$_baseUrl/api/v1/editorial/delivery/changes',
        queryParameters: {'after_cursor': afterCursor, 'limit': limit},
      );
      return _asJsonMap(response.data);
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<Map<String, dynamic>> updateEditorialItem(
    String itemId, {
    required int expectedVersion,
    String? title,
    String? body,
    Map<String, Object?>? sourceMetadata,
  }) => _authorizedRequest(
    '/api/v1/editorial/items/$itemId',
    method: 'PATCH',
    data: {
      'expected_version': expectedVersion,
      if (title != null) 'title': title,
      if (body != null) 'body': body,
      if (sourceMetadata != null) 'source_metadata': sourceMetadata,
    },
  );

  Future<List<Map<String, dynamic>>> fetchAdminAudit({int limit = 100}) =>
      authorizedGetList('/api/v1/admin/audit', queryParameters: {'limit': limit});

  Future<Map<String, dynamic>> createEditorialItem({
    required String contentType,
    required String contentKey,
    required String title,
    required String body,
    required Map<String, Object?> sourceMetadata,
  }) => authorizedPost('/api/v1/editorial/items', data: {
    'content_type': contentType,
    'content_key': contentKey,
    'title': title,
    'body': body,
    'source_metadata': sourceMetadata,
  });

  Future<Map<String, dynamic>> editorialAction(String itemId, String action, {Map<String, Object?>? data}) =>
      authorizedPost('/api/v1/editorial/items/$itemId/$action', data: data ?? const {});

  Future<Map<String, dynamic>> changeUserRole(String userId, String role) =>
      _authorizedRequest('/api/v1/admin/users/$userId/role', method: 'PATCH', data: {'role': role});

  Future<Map<String, dynamic>> setUserActive(String userId, bool active) =>
      _authorizedRequest('/api/v1/admin/users/$userId/active?active=$active', method: 'PATCH');

  /// Clears the local session and returns whether the server also confirmed revocation.
  /// A false result means the device is signed out locally, but the server session may
  /// remain valid until its expiry if the request could not reach the API.
  Future<bool> logout() async {
    var serverRevoked = false;
    try {
      if (isConfigured && await sessionStore.hasSession()) {
        await _authorizedRequest('/api/v1/auth/logout', method: 'POST');
        serverRevoked = true;
      }
    } on Object {
      // Always clear local credentials. Do not claim that server-side revocation succeeded.
    } finally {
      await sessionStore.clear();
    }
    return serverRevoked;
  }

  Future<List<Map<String, dynamic>>> authorizedGetList(
    String path, {
    Map<String, Object?>? queryParameters,
  }) async {
    _ensureConfigured();
    final token = await sessionStore.accessToken();
    if (token == null || token.isEmpty) throw const SyncApiException('سجّل الدخول أولاً.');
    try {
      Response<Object?> response;
      try {
        response = await _send(path, 'GET', token, null, queryParameters);
      } on DioException catch (error) {
        if (error.response?.statusCode != 401) rethrow;
        await _refreshSession();
        final refreshed = await sessionStore.accessToken();
        if (refreshed == null || refreshed.isEmpty) {
          throw const SyncApiException('انتهت الجلسة.', statusCode: 401);
        }
        response = await _send(path, 'GET', refreshed, null, queryParameters);
      }
      final value = response.data;
      if (value is! List) throw const SyncApiException('استجابة القائمة من الخادم غير صالحة.');
      return value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<Map<String, dynamic>> authorizedGet(
    String path, {
    Map<String, Object?>? queryParameters,
  }) => _authorizedRequest(path, method: 'GET', queryParameters: queryParameters);

  Future<Map<String, dynamic>> authorizedPost(
    String path, {
    required Map<String, Object?> data,
  }) => _authorizedRequest(path, method: 'POST', data: data);

  Future<Map<String, dynamic>> _authorizedRequest(
    String path, {
    required String method,
    Map<String, Object?>? data,
    Map<String, Object?>? queryParameters,
  }) async {
    _ensureConfigured();
    final token = await sessionStore.accessToken();
    if (token == null || token.isEmpty) {
      throw const SyncApiException('سجّل الدخول أولاً.');
    }
    try {
      final response = await _send(path, method, token, data, queryParameters);
      if (response.statusCode == 204 || response.data == null) return const {};
      return _asJsonMap(response.data);
    } on DioException catch (error) {
      if (error.response?.statusCode != 401) throw _toApiException(error);
      await _refreshSession();
      final refreshedToken = await sessionStore.accessToken();
      if (refreshedToken == null || refreshedToken.isEmpty) {
        throw const SyncApiException('انتهت الجلسة. سجّل الدخول مرة أخرى.', statusCode: 401);
      }
      try {
        final response = await _send(path, method, refreshedToken, data, queryParameters);
        if (response.statusCode == 204 || response.data == null) return const {};
        return _asJsonMap(response.data);
      } on DioException catch (retryError) {
        throw _toApiException(retryError);
      }
    }
  }

  Future<Response<Object?>> _send(
    String path,
    String method,
    String token,
    Map<String, Object?>? data,
    Map<String, Object?>? queryParameters,
  ) {
    return _dio.request<Object?>(
      '$_baseUrl$path',
      data: data,
      queryParameters: queryParameters,
      options: Options(
        method: method,
        headers: {'Authorization': 'Bearer $token'},
        contentType: Headers.jsonContentType,
      ),
    );
  }

  Future<void> _refreshSession() async {
    final active = _refreshInFlight;
    if (active != null) return active;
    final completer = Future<void>.sync(() async {
      final refreshToken = await sessionStore.refreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        await sessionStore.clear();
        throw const SyncApiException('انتهت الجلسة. سجّل الدخول مرة أخرى.', statusCode: 401);
      }
      try {
        final response = await _dio.post<Object?>(
          '$_baseUrl/api/v1/auth/refresh',
          data: {'refresh_token': refreshToken},
          options: Options(contentType: Headers.jsonContentType),
        );
        await sessionStore.save(AuthSession.fromJson(_asJsonMap(response.data)));
      } on DioException catch (error) {
        await sessionStore.clear();
        throw _toApiException(error);
      } on Object {
        await sessionStore.clear();
        rethrow;
      }
    });
    _refreshInFlight = completer;
    try {
      await completer;
    } finally {
      if (identical(_refreshInFlight, completer)) _refreshInFlight = null;
    }
  }

  Map<String, dynamic> _asJsonMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    throw const SyncApiException('استجابة الخادم غير صالحة.');
  }

  SyncApiException _toApiException(DioException error) {
    final status = error.response?.statusCode;
    final data = error.response?.data;
    var message = 'تعذر الاتصال بالخادم. تحقق من الإنترنت وعنوان API.';
    if (data is Map && data['detail'] is String) {
      message = data['detail'] as String;
    } else if (status == 401) {
      message = 'انتهت الجلسة أو أن بيانات الدخول غير صحيحة.';
    } else if (status == 409) {
      message = 'يوجد تعارض في البيانات؛ تمت المحافظة على نسخة الخادم.';
    }
    return SyncApiException(message, statusCode: status);
  }

  void _ensureConfigured() {
    if (!isConfigured) throw SyncApiException(configurationMessage);
  }
}
