import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../models/user.dart';
import '../config.dart';

/// Only the first page of each dashboard view is stored. Work notes, photos,
/// individual report details and mutations never go through this cache.
enum CacheSlot {
  home,
  allReports,
  openReports,
  resolvedReports,
  tasks,
  history,
}

typedef Snapshot = ({DateTime savedAt, Map<String, dynamic> body});

class DashboardCache {
  DashboardCache(this._storage);
  final FlutterSecureStorage _storage;
  static const lifetime = Duration(hours: 24);
  Future<void> _pending = Future.value();
  int _generation = 0;

  String _key(CacheSlot slot) => 'unifix.dashboard.v1.${slot.name}';

  String _owner(User user) => jsonEncode([
    apiBaseUrl,
    user.university.id ?? user.university.code,
    user.id,
    user.roles.toList()..sort(),
  ]);

  Future<Snapshot?> read(User user, CacheSlot slot) async {
    final generation = _generation;
    try {
      await _pending;
      final raw = await _storage.read(key: _key(slot));
      if (generation != _generation || raw == null) return null;
      final entry = jsonDecode(raw) as Map<String, dynamic>;
      if (entry['owner'] != _owner(user)) return null;
      final savedAt = DateTime.parse(entry['savedAt'] as String);
      final age = DateTime.now().difference(savedAt);
      if (age.isNegative || age >= lifetime) return null;
      return (
        savedAt: savedAt.toLocal(),
        body: entry['body'] as Map<String, dynamic>,
      );
    } catch (_) {
      // Invalid or inaccessible storage is a cache miss.
      return null;
    }
  }

  /// Bind the write to the session that issued the request. A late response
  /// must not repopulate the device after logout or session expiry.
  Future<void> Function(Map<String, dynamic>) writer(
    User user,
    CacheSlot slot,
  ) {
    final generation = _generation;
    final owner = _owner(user);
    return (body) {
      if (generation != _generation) return Future.value();
      return _pending = _pending.then((_) async {
        try {
          await _storage.write(
            key: _key(slot),
            value: jsonEncode({
              'owner': owner,
              'savedAt': DateTime.now().toUtc().toIso8601String(),
              'body': body,
            }),
          );
        } catch (_) {
          // Storage is optional. A failed write must not hide a live response.
        }
      });
    };
  }

  Future<void> clear() {
    _generation++;
    return _pending = _pending.then(
      (_) => Future.wait(
        CacheSlot.values.map((slot) async {
          try {
            await _storage.delete(key: _key(slot));
          } catch (_) {
            // Keep deleting other entries even if one key is unavailable.
          }
        }),
      ).then<void>((_) {}),
    );
  }
}
