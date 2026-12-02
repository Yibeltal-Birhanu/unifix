import 'package:flutter/foundation.dart';

/// Tiny logger used instead of `print()`.
///
/// Debug output is compiled out of release builds, and only diagnostic
/// metadata is ever logged — never tokens or passwords.
class AppLogger {
  const AppLogger(this.tag);

  final String tag;

  void debug(String message) {
    if (kDebugMode) {
      debugPrint('[$tag] $message');
    }
  }

  void error(String message, [Object? error]) {
    if (kDebugMode) {
      debugPrint('[$tag] $message${error == null ? '' : ': $error'}');
    }
  }
}

const AppLogger appLog = AppLogger('UniFix');
