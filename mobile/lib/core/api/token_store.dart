import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../models/user.dart';
import '../config.dart';
import '../logger.dart';
import '../storage/dashboard_cache.dart';

class StoredTokens {
  const StoredTokens({required this.accessToken, required this.refreshToken});

  final String accessToken;
  final String refreshToken;
}

/// Tokens and the cached user profile live in secure storage.
///
/// Storage failures are logged and swallowed: the in-memory session still
/// works for the current run, the user simply has to sign in next time.
class TokenStore {
  TokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  // An installation can switch between the emulator and a hosted build.
  // Never restore another server's credentials or cached identity.
  static final String _scope = base64Url.encode(utf8.encode(apiOrigin));
  static final String _accessKey = 'unifix.$_scope.access_token';
  static final String _refreshKey = 'unifix.$_scope.refresh_token';
  static final String _userKey = 'unifix.$_scope.cached_user';

  final FlutterSecureStorage _storage;
  late final dashboardCache = DashboardCache(_storage);

  Future<StoredTokens?> readTokens() async {
    try {
      final String? access = await _storage.read(key: _accessKey);
      final String? refresh = await _storage.read(key: _refreshKey);
      if (access == null || access.isEmpty) return null;
      return StoredTokens(accessToken: access, refreshToken: refresh ?? '');
    } catch (error) {
      appLog.error('Could not read tokens from secure storage', error);
      return null;
    }
  }

  Future<void> writeTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    try {
      await Future.wait<void>(<Future<void>>[
        _storage.write(key: _accessKey, value: accessToken),
        _storage.write(key: _refreshKey, value: refreshToken),
      ]);
    } catch (error) {
      appLog.error('Could not persist tokens', error);
    }
  }

  Future<User?> readUser() async {
    try {
      final String? raw = await _storage.read(key: _userKey);
      if (raw == null || raw.isEmpty) return null;
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return User.fromJson(decoded);
      return null;
    } catch (error) {
      appLog.error('Could not read cached user', error);
      return null;
    }
  }

  Future<void> writeUser(User user) async {
    try {
      await _storage.write(key: _userKey, value: jsonEncode(user.toJson()));
    } catch (error) {
      appLog.error('Could not cache user', error);
    }
  }

  Future<void> clear() async {
    try {
      await Future.wait<void>(<Future<void>>[
        _storage.delete(key: _accessKey),
        _storage.delete(key: _refreshKey),
        _storage.delete(key: _userKey),
        dashboardCache.clear(),
      ]);
    } catch (error) {
      appLog.error('Could not clear secure storage', error);
    }
  }
}
