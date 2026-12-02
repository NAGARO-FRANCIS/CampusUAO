import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../features/auth/data/token_storage.dart';
import '../../features/auth/presentation/session.dart';
import '../config.dart';
import 'auth_interceptor.dart';

final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => TokenStorage(const FlutterSecureStorage()),
);
final dioProvider = Provider<Dio>((ref) {
  final options = BaseOptions(
    baseUrl: apiUrl,
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(
      seconds: 15,
    ), // le mode perturbations ajoute jusqu'à 5 s
  );
  final dio = Dio(options);
  dio.interceptors.add(
    AuthInterceptor(
      storage: ref.watch(tokenStorageProvider),
      dio: dio,
      refreshDio: Dio(options),
      onSessionExpired: () => ref.read(sessionProvider.notifier).expired(),
    ),
  );
  if (kDebugMode) dio.interceptors.add(LogInterceptor(responseBody: false));
  return dio;
});
