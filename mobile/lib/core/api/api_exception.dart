import 'dart:convert';

import 'package:dio/dio.dart';

/// Normalised error for every API call.
///
/// The API returns RFC 9457 `application/problem+json`, so we keep the stable
/// `code`, the human `detail`, the `traceId` and per-field validation errors.
class ApiException implements Exception {
  ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.title,
    this.detail,
    this.traceId,
    this.fieldErrors = const <String, List<String>>{},
    this.isNetwork = false,
  });

  final String message;
  final int? statusCode;
  final String? code;
  final String? title;
  final String? detail;
  final String? traceId;
  final Map<String, List<String>> fieldErrors;
  final bool isNetwork;
  static const timeoutMessage =
      'UniFix took too long to respond. Please try again.';
  bool get isTimeout => code == 'request_timeout';
  bool get isConnectionFailure => isNetwork && !isTimeout;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isQrNotFound => code == 'qr_not_found' || statusCode == 404;
  bool get isQrRevoked => code == 'qr_revoked' || statusCode == 410;
  bool get isFacilityInactive => code == 'facility_inactive' || statusCode == 403;
  bool get isRateLimited => statusCode == 429;

  factory ApiException.fromDio(DioException error) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return ApiException(
        code: 'request_timeout',
        message: timeoutMessage,
        isNetwork: true,
      );
    }
    if (error.type == DioExceptionType.connectionError) {
      return ApiException(
        message: 'No connection. Check your internet and try again.',
        isNetwork: true,
      );
    }

    if (error.type == DioExceptionType.cancel) {
      return ApiException(message: 'The request was cancelled.');
    }

    final Response<dynamic>? response = error.response;
    if (response == null) {
      return ApiException(
        message: 'Something went wrong. Please try again.',
        isNetwork: true,
      );
    }

    Map<String, dynamic>? body;
    final Object? data = response.data;
    if (data is Map<String, dynamic>) {
      body = data;
    } else if (data is Map) {
      body = data.map((Object? key, Object? value) => MapEntry(key.toString(), value));
    } else if (data is String && data.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(data);
        if (decoded is Map<String, dynamic>) body = decoded;
      } on FormatException {
        // Not JSON: fall through to the generic message.
      }
    }

    final Map<String, List<String>> fieldErrors = <String, List<String>>{};
    final Object? rawErrors = body?['errors'];
    if (rawErrors is Map) {
      rawErrors.forEach((Object? key, Object? value) {
        if (value is List) {
          fieldErrors[key.toString()] =
              value.map((Object? item) => item.toString()).toList(growable: false);
        } else if (value != null) {
          fieldErrors[key.toString()] = <String>[value.toString()];
        }
      });
    }

    final String? code = body?['code'] as String?;
    final String? detail = body?['detail'] as String?;
    final String? title = body?['title'] as String?;

    return ApiException(
      message: detail ?? title ?? _fallbackMessage(response.statusCode, code),
      statusCode: response.statusCode,
      code: code,
      title: title,
      detail: detail,
      traceId: body?['traceId'] as String? ?? response.headers.value('x-trace-id'),
      fieldErrors: fieldErrors,
    );
  }

  static String _fallbackMessage(int? status, String? code) {
    if (code == 'qr_not_found') return 'This code is not recognised.';
    if (code == 'qr_revoked') return 'This code has been replaced.';
    if (code == 'facility_inactive') return 'This room is not available for reports.';
    return switch (status) {
      400 => 'The request could not be understood. Please check the details.',
      401 => 'Your session has expired. Please sign in again.',
      403 => 'You do not have permission to do that.',
      404 => 'We could not find what you were looking for.',
      409 => 'This could not be completed. Please refresh and try again.',
      410 => 'This code has been replaced.',
      413 => 'That photo is too large. Choose one under 10 MB.',
      415 => 'That file type is not supported. Use a JPEG, PNG or WebP photo.',
      422 => 'Some details are not valid. Please check the form.',
      429 => 'Too many attempts. Please wait a moment and try again.',
      _ => 'Something went wrong. Please try again.',
    };
  }

  @override
  String toString() => message;
}
