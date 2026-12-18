import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';

import '../../models/duplicate_hint.dart';
import '../../models/facility.dart';
import '../../models/notification.dart';
import '../../models/report.dart';
import '../../models/technician.dart';
import '../../models/user.dart';
import '../config.dart';
import '../logger.dart';
import 'api_exception.dart';
import 'token_store.dart';

const AppLogger _log = AppLogger('ApiClient');

/// The single HTTP entry point for the app.
///
/// Responsibilities:
/// - attach the bearer token,
/// - refresh once on a 401 and replay the request,
/// - sign the user out when the refresh fails,
/// - normalise errors into [ApiException].
class ApiClient {
  ApiClient({required TokenStore tokenStore}) : _tokenStore = tokenStore {
    _dio = Dio(
      BaseOptions(
        baseUrl: apiBaseUrl,
        connectTimeout: kConnectTimeout,
        receiveTimeout: kReceiveTimeout,
        listFormat: ListFormat.multi,
        headers: const <String, String>{'Accept': 'application/json'},
      ),
    );
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (RequestOptions options, RequestInterceptorHandler handler) {
          if (options.extra['skipAuth'] != true && _accessToken != null) {
            options.headers['Authorization'] = 'Bearer $_accessToken';
          }
          handler.next(options);
        },
        onError: (DioException error, ErrorInterceptorHandler handler) async {
          final RequestOptions request = error.requestOptions;
          final bool isAuthCall =
              request.path.contains('/auth/login') ||
              request.path.contains('/auth/refresh');
          final bool alreadyRetried = request.extra['retried'] == true;
          final bool shouldRefresh =
              error.response?.statusCode == 401 &&
              !isAuthCall &&
              request.extra['skipRefresh'] != true &&
              !alreadyRetried;

          if (!shouldRefresh) {
            handler.next(error);
            return;
          }

          final bool refreshed = await _refreshTokens();
          if (!refreshed) {
            await clearSession();
            onSessionExpired?.call();
            handler.next(error);
            return;
          }

          request.extra['retried'] = true;
          request.headers['Authorization'] = 'Bearer $_accessToken';
          try {
            final Response<dynamic> response = await _dio.fetch<dynamic>(
              request,
            );
            handler.resolve(response);
          } on DioException catch (retryError) {
            handler.next(retryError);
          }
        },
      ),
    );
  }

  final TokenStore _tokenStore;
  late final Dio _dio;

  String? _accessToken;
  String? _refreshToken;
  Future<bool>? _refreshInFlight;

  /// Set by the auth controller so a failed refresh can send the user to login.
  void Function()? onSessionExpired;

  String? get accessToken => _accessToken;

  /// Absolute URL for a media path returned by the API.
  String mediaUrl(String url) {
    if (url.isEmpty) return '';
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    if (url.startsWith('/')) return '$apiOrigin$url';
    return '$apiOrigin/$url';
  }

  // ---------------------------------------------------------------------------
  // Session
  // ---------------------------------------------------------------------------

  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        '/auth/login',
        data: <String, dynamic>{'identifier': identifier.trim(), 'password': password},
        options: Options(
          extra: <String, dynamic>{'skipAuth': true, 'skipRefresh': true},
        ),
      );
      final AuthSession session = AuthSession.fromJson(_asMap(response.data));
      _accessToken = session.accessToken;
      _refreshToken = session.refreshToken;
      await _tokenStore.writeTokens(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
      );
      return session;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  /// Requests a self-service member account. The API answers 202: the account
  /// stays Pending until a university admin approves it, so no session is issued.
  Future<SignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
    required String universityCode,
    required String role,
    String? universityIdNumber,
    String? joinCode,
  }) async {
    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        '/auth/register',
        data: <String, dynamic>{
          'fullName': fullName.trim(),
          'email': email.trim(),
          'password': password,
          'universityCode': universityCode.trim().toUpperCase(),
          'role': role,
          'universityIdNumber': universityIdNumber?.trim().isEmpty ?? true
              ? null
              : universityIdNumber!.trim().toUpperCase(),
          'joinCode': joinCode?.trim().isEmpty ?? true
              ? null
              : joinCode!.trim().toUpperCase(),
        },
        options: Options(
          extra: <String, dynamic>{'skipAuth': true, 'skipRefresh': true},
        ),
      );
      return SignUpResult.fromJson(_asMap(response.data));
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  /// Loads persisted tokens into memory. Returns true when a token was found.
  Future<bool> restoreSession() async {
    final StoredTokens? tokens = await _tokenStore.readTokens();
    if (tokens == null) return false;
    _accessToken = tokens.accessToken;
    _refreshToken = tokens.refreshToken;
    return true;
  }

  Future<User?> cachedUser() => _tokenStore.readUser();

  Future<void> cacheUser(User user) => _tokenStore.writeUser(user);

  Future<void> clearSession() async {
    _accessToken = null;
    _refreshToken = null;
    await _tokenStore.clear();
  }

  Future<void> logout() async {
    try {
      if (_refreshToken != null && _refreshToken!.isNotEmpty) {
        await _dio.post<dynamic>(
          '/auth/logout',
          data: <String, dynamic>{'refreshToken': _refreshToken},
          options: Options(extra: <String, dynamic>{'skipRefresh': true}),
        );
      }
    } on DioException catch (error) {
      _log.debug('Logout call failed: ${error.message}');
    } finally {
      await clearSession();
    }
  }

  Future<bool> _refreshTokens() {
    final Future<bool>? existing = _refreshInFlight;
    if (existing != null) return existing;
    final Future<bool> future = _performRefresh();
    _refreshInFlight = future;
    return future.whenComplete(() {
      _refreshInFlight = null;
    });
  }

  Future<bool> _performRefresh() async {
    final String? refreshToken = _refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) return false;
    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        '/auth/refresh',
        data: <String, dynamic>{'refreshToken': refreshToken},
        options: Options(
          extra: <String, dynamic>{'skipAuth': true, 'skipRefresh': true},
        ),
      );
      final Map<String, dynamic> body = _asMap(response.data);
      final String? access = body['accessToken'] as String?;
      if (access == null || access.isEmpty) return false;
      final String? rotated = body['refreshToken'] as String?;
      _accessToken = access;
      if (rotated != null && rotated.isNotEmpty) {
        _refreshToken = rotated;
      }
      await _tokenStore.writeTokens(
        accessToken: access,
        refreshToken: _refreshToken ?? refreshToken,
      );
      return true;
    } on DioException catch (error) {
      _log.debug(
        'Token refresh failed: ${error.response?.statusCode ?? error.type}',
      );
      return false;
    } catch (error) {
      _log.error('Unexpected refresh failure', error);
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Password recovery
  // ---------------------------------------------------------------------------

  /// Returns a token only when the server runs in development mode; production
  /// returns null and delivers the token by email.
  Future<String?> forgotPassword(String email, {String? universityCode}) async {
    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        '/auth/forgot-password',
        data: <String, dynamic>{
          'email': email.trim(),
          'universityCode': universityCode?.trim().isEmpty ?? true
              ? null
              : universityCode!.trim().toUpperCase(),
        },
        options: Options(
          extra: <String, dynamic>{'skipAuth': true, 'skipRefresh': true},
        ),
      );
      return _asMap(response.data)['token'] as String?;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> resetPassword(String token, String newPassword) async {
    try {
      await _dio.post<dynamic>(
        '/auth/reset-password',
        data: <String, dynamic>{
          'token': token.trim(),
          'newPassword': newPassword,
        },
        options: Options(
          extra: <String, dynamic>{'skipAuth': true, 'skipRefresh': true},
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    try {
      await _dio.post<dynamic>(
        '/me/password',
        data: <String, dynamic>{
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
        options: Options(extra: <String, dynamic>{'skipRefresh': true}),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  // ---------------------------------------------------------------------------
  // Profile
  // ---------------------------------------------------------------------------

  Future<User> me() async {
    final dynamic data = await _get('/me');
    return User.fromJson(_asMap(data));
  }

  // ---------------------------------------------------------------------------
  // OS push device registration
  // ---------------------------------------------------------------------------

  Future<void> registerPushToken({
    required String token,
    required String platform,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/devices/push-token',
        data: <String, dynamic>{'token': token, 'platform': platform},
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> removePushToken(String token) async {
    try {
      await _dio.delete<dynamic>(
        '/devices/push-token',
        data: <String, dynamic>{'token': token},
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  // ---------------------------------------------------------------------------
  // Reports
  // ---------------------------------------------------------------------------

  Future<ReportPage> reports({
    int limit = 25,
    String? cursor,
    List<String> statuses = const <String>[],
  }) async {
    final Map<String, dynamic> query = <String, dynamic>{'limit': limit};
    if (cursor != null && cursor.isNotEmpty) query['cursor'] = cursor;
    if (statuses.isNotEmpty) query['status'] = statuses.join(',');
    final dynamic data = await _get('/reports', query: query);
    return ReportPage.fromJson(_asMap(data));
  }

  Future<ReportDetail> report(String id) async {
    final dynamic data = await _get('/reports/${Uri.encodeComponent(id)}');
    return ReportDetail.fromJson(_asMap(data));
  }

  /// Warn before submitting a second open report for the same room + category.
  Future<DuplicateHint> duplicateHint({
    required String locationId,
    required String categoryId,
  }) async {
    final dynamic data = await _get(
      '/reports/duplicate-hint',
      query: <String, dynamic>{
        'locationId': locationId,
        'categoryId': categoryId,
      },
    );
    return DuplicateHint.fromJson(_asMap(data));
  }

  Future<CreatedReport> createReport({
    required String title,
    required String categoryId,
    required String locationId,
    required String description,
    required String priority,
    required String idempotencyKey,
    String? qrToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'title': title.trim(),
      'categoryId': categoryId,
      'locationId': locationId,
      'description': description.trim(),
      'priority': priority,
    };
    if (qrToken != null && qrToken.isNotEmpty) body['qrToken'] = qrToken;
    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        '/reports',
        data: body,
        options: Options(
          headers: <String, dynamic>{'Idempotency-Key': idempotencyKey},
        ),
      );
      return CreatedReport.fromJson(_asMap(response.data));
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<ReportDetail> submitFeedback(
    String reportId, {
    required int rating,
    String? comment,
  }) async {
    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        '/reports/${Uri.encodeComponent(reportId)}/feedback',
        data: <String, dynamic>{'rating': rating, 'comment': comment},
      );
      return ReportDetail.fromJson(_asMap(response.data));
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> uploadReportImage({
    required String reportId,
    required Uint8List bytes,
    required String filename,
    required String contentType,
    void Function(int sent, int total)? onProgress,
  }) async {
    await _uploadImage(
      reportId: reportId,
      kind: 'Problem',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
      onProgress: onProgress,
    );
  }

  /// Completion evidence is uploaded as `Completion`, never as a problem photo.
  Future<MediaUpload> uploadCompletionImage({
    required String reportId,
    required Uint8List bytes,
    required String filename,
    required String contentType,
    void Function(int sent, int total)? onProgress,
  }) async {
    final dynamic data = await _uploadImage(
      reportId: reportId,
      kind: 'Completion',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
      onProgress: onProgress,
    );
    return MediaUpload.fromJson(_asMap(data));
  }

  Future<dynamic> _uploadImage({
    required String reportId,
    required String kind,
    required Uint8List bytes,
    required String filename,
    required String contentType,
    void Function(int sent, int total)? onProgress,
  }) async {
    MediaType? mediaType;
    try {
      mediaType = MediaType.parse(contentType);
    } on FormatException {
      mediaType = null;
    }
    final FormData form = FormData.fromMap(<String, dynamic>{
      'kind': kind,
      'file': MultipartFile.fromBytes(
        bytes,
        filename: filename,
        contentType: mediaType,
      ),
    });
    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        '/reports/${Uri.encodeComponent(reportId)}/images',
        data: form,
        onSendProgress: onProgress,
      );
      return response.data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  // ---------------------------------------------------------------------------
  // Technician workflow
  // ---------------------------------------------------------------------------

  Future<AssignmentPage> assignments({
    required String status,
    int limit = 25,
    String? cursor,
  }) async {
    final Map<String, dynamic> query = <String, dynamic>{
      'status': status,
      'limit': limit,
    };
    if (cursor != null && cursor.isNotEmpty) query['cursor'] = cursor;
    final dynamic data = await _get('/assignments/my', query: query);
    return AssignmentPage.fromJson(_asMap(data));
  }

  // ---------------------------------------------------------------------------
  // Notification inbox
  // ---------------------------------------------------------------------------

  Future<NotificationPage> notifications({
    int limit = 20,
    String? cursor,
  }) async {
    final Map<String, dynamic> query = <String, dynamic>{'limit': limit};
    if (cursor != null && cursor.isNotEmpty) query['cursor'] = cursor;
    final dynamic data = await _get('/notifications', query: query);
    return NotificationPage.fromJson(_asMap(data));
  }

  Future<int> unreadCount() async {
    final dynamic data = await _get('/notifications/unread-count');
    return (_asMap(data)['count'] as num?)?.toInt() ?? 0;
  }

  /// Marks one notification read; returns the remaining unread count.
  Future<int> markNotificationRead(String id) async {
    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        '/notifications/${Uri.encodeComponent(id)}/read',
      );
      return (_asMap(response.data)['count'] as num?)?.toInt() ?? 0;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  /// Marks everything read; returns the remaining unread count (always 0).
  Future<int> markAllNotificationsRead() async {
    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        '/notifications/read-all',
      );
      return (_asMap(response.data)['count'] as num?)?.toInt() ?? 0;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<List<WorkUpdateItem>> workUpdates(String reportId) async {
    final dynamic data = await _get(
      '/reports/${Uri.encodeComponent(reportId)}/work-updates',
    );
    return _asList(data)
        .whereType<Map<String, dynamic>>()
        .map(WorkUpdateItem.fromJson)
        .toList(growable: false);
  }

  Future<WorkUpdateItem> addWorkNote(
    String reportId,
    String description,
  ) async {
    return _postWorkUpdate(reportId, '/work-updates', <String, dynamic>{
      'description': description.trim(),
    });
  }

  Future<WorkUpdateItem> logWorkTime(
    String reportId, {
    required int minutes,
    String? description,
  }) async {
    return _postWorkUpdate(reportId, '/work-updates/time', <String, dynamic>{
      'minutes': minutes,
      if (description != null && description.trim().isNotEmpty)
        'description': description.trim(),
    });
  }

  Future<WorkUpdateItem> _postWorkUpdate(
    String reportId,
    String suffix,
    Map<String, dynamic> body,
  ) async {
    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        '/reports/${Uri.encodeComponent(reportId)}$suffix',
        data: body,
      );
      return WorkUpdateItem.fromJson(_asMap(response.data));
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<ReportDetail> acceptTask(String reportId, String rowVersion) =>
      _taskAction(reportId, '/accept', <String, dynamic>{
        'rowVersion': rowVersion,
      });

  Future<ReportDetail> holdTask(
    String reportId,
    String note,
    String rowVersion,
  ) => _taskAction(reportId, '/hold', <String, dynamic>{
    'note': note.trim(),
    'rowVersion': rowVersion,
  });

  Future<ReportDetail> resumeTask(
    String reportId,
    String note,
    String rowVersion,
  ) => _taskAction(reportId, '/resume', <String, dynamic>{
    'note': note.trim(),
    'rowVersion': rowVersion,
  });

  Future<ReportDetail> submitForVerification(
    String reportId, {
    required List<String> evidenceMediaIds,
    required String rowVersion,
    String? note,
  }) => _taskAction(reportId, '/submit', <String, dynamic>{
    'evidenceMediaIds': evidenceMediaIds,
    'rowVersion': rowVersion,
    if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
  });

  Future<ReportDetail> _taskAction(
    String reportId,
    String suffix,
    Map<String, dynamic> body,
  ) async {
    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        '/reports/${Uri.encodeComponent(reportId)}$suffix',
        data: body,
      );
      return ReportDetail.fromJson(_asMap(response.data));
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  /// Generic status transition (PATCH /reports/{id}/status). Used by the
  /// reporter's reopen; the server enforces which edges each role may take.
  Future<ReportDetail> changeStatus(
    String reportId, {
    required String to,
    required String rowVersion,
    String? note,
  }) async {
    try {
      final Response<dynamic> response = await _dio.patch<dynamic>(
        '/reports/${Uri.encodeComponent(reportId)}/status',
        data: <String, dynamic>{
          'to': to,
          'rowVersion': rowVersion,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
      );
      return ReportDetail.fromJson(_asMap(response.data));
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  // ---------------------------------------------------------------------------
  // Facilities and catalog
  // ---------------------------------------------------------------------------

  Future<Facility> facility(String token) async {
    final dynamic data = await _get(
      '/facilities/${Uri.encodeComponent(token)}',
    );
    return Facility.fromJson(_asMap(data));
  }

  Future<List<Building>> buildings() async {
    final dynamic data = await _get('/buildings');
    return _asList(data)
        .whereType<Map<String, dynamic>>()
        .map(Building.fromJson)
        .toList(growable: false);
  }

  Future<List<LocationItem>> locations({String? buildingId}) async {
    final Map<String, dynamic> query = <String, dynamic>{};
    if (buildingId != null) query['buildingId'] = buildingId;
    final dynamic data = await _get('/locations', query: query);
    return _asList(data)
        .whereType<Map<String, dynamic>>()
        .map(LocationItem.fromJson)
        .toList(growable: false);
  }

  Future<List<Category>> categories() async {
    final dynamic data = await _get('/categories');
    return _asList(data)
        .whereType<Map<String, dynamic>>()
        .map(Category.fromJson)
        .toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  Future<dynamic> _get(String path, {Map<String, dynamic>? query}) async {
    try {
      final Response<dynamic> response = await _dio.get<dynamic>(
        path,
        queryParameters: query,
      );
      return response.data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) {
      return data.map(
        (Object? key, Object? value) => MapEntry(key.toString(), value),
      );
    }
    throw ApiException(message: 'The server returned an unexpected response.');
  }

  List<dynamic> _asList(dynamic data) {
    if (data is List) return data;
    if (data is Map) {
      final Object? items = data['items'];
      if (items is List) return items;
    }
    return const <dynamic>[];
  }
}
