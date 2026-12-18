class University {
  const University({required this.name, required this.code, this.id});

  final String? id;
  final String name;
  final String code;

  factory University.fromJson(Map<String, dynamic> json) {
    return University(
      id: json['id'] as String?,
      name: json['name'] as String? ?? 'University',
      code: json['code'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'name': name,
        'code': code,
      };
}

class User {
  const User({
    required this.id,
    required this.fullName,
    required this.email,
    required this.roles,
    required this.university,
  });

  final String id;
  final String fullName;
  final String email;
  final List<String> roles;
  final University university;

  String get firstName {
    final List<String> parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? fullName : parts.first;
  }

  String get initials {
    final List<String> parts =
        fullName.trim().split(RegExp(r'\s+')).where((String p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'.toUpperCase();
  }

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as String? ?? '',
      fullName: json['fullName'] as String? ?? 'Student',
      email: json['email'] as String? ?? '',
      roles: (json['roles'] as List<dynamic>? ?? const <dynamic>[])
          .map((dynamic role) => role.toString())
          .toList(growable: false),
      university: University.fromJson(
        (json['university'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'fullName': fullName,
        'email': email,
        'roles': roles,
        'university': university.toJson(),
      };
}

class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
    required this.user,
  });

  final String accessToken;
  final String refreshToken;
  final int expiresIn;
  final User user;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      accessToken: json['accessToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? '',
      expiresIn: (json['expiresIn'] as num?)?.toInt() ?? 0,
      user: User.fromJson(
        (json['user'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
    );
  }
}

/// Answer to a self-service sign-up request. The account is always created
/// Pending, so no tokens come back with it.
class SignUpResult {
  const SignUpResult({required this.approvalStatus, required this.message});

  final String approvalStatus;
  final String message;

  factory SignUpResult.fromJson(Map<String, dynamic> json) {
    return SignUpResult(
      approvalStatus: json['approvalStatus'] as String? ?? 'Pending',
      message: json['message'] as String? ?? '',
    );
  }
}
