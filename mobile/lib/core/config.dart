import 'package:flutter/foundation.dart';

/// Use the hosted API on every platform unless a developer explicitly sets
/// --dart-define=API_BASE_URL to another versioned endpoint.
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://unifix-api-58jc.onrender.com/api/v1',
);

/// Origin (scheme + host + port) used to resolve relative media URLs.
String get apiOrigin => Uri.parse(apiBaseUrl).origin;

// Render can take more than 30 seconds to respond after being idle.
const Duration kReceiveTimeout = Duration(seconds: 90);
// The browser adapter includes the wait for response headers in this timer.
const Duration kConnectTimeout = kIsWeb ? kReceiveTimeout : Duration(seconds: 15);
