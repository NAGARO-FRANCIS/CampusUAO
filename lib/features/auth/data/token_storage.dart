import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../domain/user.dart';

/// Jetons et utilisateur courant, chiffrés par le Keystore Android.
class TokenStorage {
  TokenStorage(this._storage);
  final FlutterSecureStorage _storage;
  static const _access = 'access_token';
  static const _refresh = 'refresh_token';
  static const _user = 'current_user';
  Future<String?> get accessToken => _storage.read(key: _access);
  Future<String?> get refreshToken => _storage.read(key: _refresh);
  Future<void> save({required String access, required String refresh}) async {
    await _storage.write(key: _access, value: access);
    await _storage.write(key: _refresh, value: refresh);
  }

  /// L'utilisateur est mémorisé pour pouvoir démarrer l'application hors ligne.
  Future<void> saveUser(User user) =>
      _storage.write(key: _user, value: jsonEncode(user.toJson()));
  Future<User?> readUser() async {
    final raw = await _storage.read(key: _user);
    return raw == null
        ? null
        : User.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> clear() => _storage.deleteAll();
}
