import 'package:flutter/foundation.dart';

/// Base URL for the UniFix API.
///
/// Android emulators reach the host machine on 10.0.2.2, so that is the
/// default. Web builds should pass:
/// `--dart-define=API_BASE_URL=http://localhost:5080/api/v1`.
const String _configuredBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:5080/api/v1',
);

String get apiBaseUrl {
  // Convenience for Chrome/local web builds where 10.0.2.2 does not resolve.
  if (kIsWeb && _configuredBaseUrl.contains('10.0.2.2')) {
    return 'http://localhost:5080/api/v1';
  }
  return _configuredBaseUrl;
}

/// Origin (scheme + host + port) used to resolve relative media URLs.
String get apiOrigin => Uri.parse(apiBaseUrl).origin;

const Duration kConnectTimeout = Duration(seconds: 15);
const Duration kReceiveTimeout = Duration(seconds: 25);
