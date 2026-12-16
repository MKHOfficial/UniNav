import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthUser {
  final int id;
  final String name;
  final String? phoneNumber;
  final String? email;
  final bool emailVerified;
  final bool emailFormatValidated;
  final bool phoneVerified;
  final bool universityVerified;

  const AuthUser({
    required this.id,
    required this.name,
    this.phoneNumber,
    this.email,
    this.emailVerified = false,
    this.emailFormatValidated = false,
    required this.phoneVerified,
    required this.universityVerified,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: int.parse(json['id'].toString()),
    name: json['name'] as String,
    phoneNumber: json['phone_number'] as String?,
    email: json['email'] as String?,
    emailVerified: json['email_verified'] as bool? ?? false,
    emailFormatValidated: json['email_format_validated'] as bool? ?? false,
    phoneVerified: json['phone_verified'] as bool? ?? false,
    universityVerified: json['university_verified'] as bool? ?? false,
  );
}

class AuthSession {
  final String accessToken;
  final AuthUser user;

  const AuthSession({required this.accessToken, required this.user});

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
    accessToken: json['access_token'] as String,
    user: AuthUser.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
  );
}

class AuthStore {
  AuthStore._();

  static final AuthStore instance = AuthStore._();
  static const _accessTokenKey = 'uninav.accessToken';
  static const _storage = FlutterSecureStorage();

  Future<String?> readAccessToken() => _storage.read(key: _accessTokenKey);

  Future<void> saveAccessToken(String token) =>
      _storage.write(key: _accessTokenKey, value: token);

  Future<void> clearAccessToken() => _storage.delete(key: _accessTokenKey);
}
