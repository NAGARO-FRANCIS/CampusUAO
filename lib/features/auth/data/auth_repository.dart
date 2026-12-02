import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_failures.dart';
import '../../../core/network/providers.dart';
import '../domain/user.dart';
import 'token_storage.dart';

class AuthRepository {
  AuthRepository(this._dio, this._storage);
  final Dio _dio;
  final TokenStorage _storage;
  Future<User> login(String email, String password) =>
      _authenticate('/auth/login', {'email': email, 'password': password});
  Future<User> register({
    required String email,
    required String password,
    required String fullName,
    String? group,
  }) => _authenticate('/auth/register', {
    'email': email,
    'password': password,
    'fullName': fullName,
    if (group != null && group.isNotEmpty) 'group': group,
  });
  Future<User> _authenticate(String path, Map<String, dynamic> body) =>
      guardDio(() async {
        final r = await _dio.post<Map<String, dynamic>>(path, data: body);
        final data = r.data!;
        await _storage.save(
          access: data['accessToken'] as String,
          refresh: data['refreshToken'] as String,
        );
        final user = User.fromJson(data['user'] as Map<String, dynamic>);
        await _storage.saveUser(user);
        return user;
      });
  Future<bool> hasSession() async => await _storage.refreshToken != null;
  Future<User> me() => guardDio(() async {
    final r = await _dio.get<Map<String, dynamic>>('/users/me');
    final user = User.fromJson(r.data!);
    await _storage.saveUser(user);
    return user;
  });
  Future<User?> cachedUser() => _storage.readUser();

  /// Révoque la session côté serveur si possible, puis efface tout localement.
  Future<void> logout() async {
    final refresh = await _storage.refreshToken;
    if (refresh != null) {
      try {
        await _dio.post<void>('/auth/logout', data: {'refreshToken': refresh});
      } on DioException {
        // hors ligne : la session expirera d'elle-même côté serveur
      }
    }
    await _storage.clear();
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) =>
      AuthRepository(ref.watch(dioProvider), ref.watch(tokenStorageProvider)),
);
