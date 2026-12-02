class Category {
  const Category({
    required this.id,
    required this.name,
    required this.defaultPriority,
  });

  final String id;
  final String name;
  final String defaultPriority;

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'General',
      defaultPriority: json['defaultPriority'] as String? ?? 'Normal',
    );
  }
}

class Building {
  const Building({required this.id, required this.name, required this.code});

  final String id;
  final String name;
  final String code;

  factory Building.fromJson(Map<String, dynamic> json) {
    return Building(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Building',
      code: json['code'] as String? ?? '',
    );
  }
}

class LocationItem {
  const LocationItem({
    required this.id,
    required this.name,
    required this.code,
    required this.type,
  });

  final String id;
  final String name;
  final String code;
  final String type;

  factory LocationItem.fromJson(Map<String, dynamic> json) {
    return LocationItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Room',
      code: json['code'] as String? ?? '',
      type: json['type'] as String? ?? 'Room',
    );
  }
}

class Facility {
  const Facility({
    required this.locationId,
    required this.name,
    required this.code,
    required this.type,
    required this.floor,
    required this.buildingName,
    required this.universityName,
    required this.categories,
  });

  final String locationId;
  final String name;
  final String code;
  final String type;
  final String? floor;
  final String buildingName;
  final String universityName;
  final List<Category> categories;

  String get buildingAndRoom => buildingName.isEmpty ? name : '$buildingName · $name';

  factory Facility.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> building =
        (json['building'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final Map<String, dynamic> university =
        (json['university'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    return Facility(
      locationId: json['locationId'] as String? ?? '',
      name: json['name'] as String? ?? 'Room',
      code: json['code'] as String? ?? '',
      type: json['type'] as String? ?? 'Room',
      floor: json['floor']?.toString(),
      buildingName: building['name'] as String? ?? '',
      universityName: university['name'] as String? ?? '',
      categories: (json['categories'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(Category.fromJson)
          .toList(growable: false),
    );
  }
}
