import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A report being composed. Kept on the device only — the API has no draft endpoint.
class ReportDraft {
  const ReportDraft({
    required this.idempotencyKey,
    this.token,
    this.title = '',
    this.description = '',
    this.categoryId,
    this.buildingId,
    this.locationId,
    this.priority = 'Normal',
    this.priorityTouched = false,
    this.photos = const <String>[],
  });

  final String idempotencyKey;
  final String? token;
  final String title;
  final String description;
  final String? categoryId;
  final String? buildingId;
  final String? locationId;
  final String priority;
  final bool priorityTouched;
  final List<String> photos;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'idempotencyKey': idempotencyKey,
        'token': token,
        'title': title,
        'description': description,
        'categoryId': categoryId,
        'buildingId': buildingId,
        'locationId': locationId,
        'priority': priority,
        'priorityTouched': priorityTouched,
        'photos': photos,
      };

  factory ReportDraft.fromJson(Map<String, dynamic> json) => ReportDraft(
        idempotencyKey: json['idempotencyKey'] as String? ?? '',
        token: json['token'] as String?,
        title: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        categoryId: json['categoryId'] as String?,
        buildingId: json['buildingId'] as String?,
        locationId: json['locationId'] as String?,
        priority: json['priority'] as String? ?? 'Normal',
        priorityTouched: json['priorityTouched'] as bool? ?? false,
        photos: (json['photos'] as List<dynamic>?)
                ?.map((dynamic item) => item.toString())
                .toList(growable: false) ??
            const <String>[],
      );
}

/// Single in-flight draft plus its photos, stored outside the app cache directory.
class ReportDraftStore {
  const ReportDraftStore();

  static const String _key = 'report.draft.v1';

  Future<ReportDraft?> read() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final Map<String, dynamic> json =
          jsonDecode(raw) as Map<String, dynamic>;
      return ReportDraft.fromJson(json);
    } catch (_) {
      await prefs.remove(_key);
      return null;
    }
  }

  Future<void> write(ReportDraft draft) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(draft.toJson()));
  }

  Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// Copies a picked photo into a stable path so it survives an app restart.
  Future<String> savePhoto(Uint8List bytes, String name) async {
    final Directory dir = Directory('${(await getApplicationDocumentsDirectory()).path}/report_drafts');
    if (!dir.existsSync()) await dir.create(recursive: true);
    final String safeName = name.replaceAll(RegExp(r'[^A-Za-z0-9.]'), '_');
    final String path = '${dir.path}/${DateTime.now().microsecondsSinceEpoch}_$safeName';
    await File(path).writeAsBytes(bytes);
    return path;
  }

  Future<void> removePhoto(String path) async {
    try {
      final File file = File(path);
      if (file.existsSync()) await file.delete();
    } catch (_) {
      // A missing draft photo is harmless; the draft JSON is still valid.
    }
  }
}
