import 'package:dio/dio.dart';
import '../failures.dart';

/// Traduit une erreur dio en AppFailure.
/// Les dépôts ne laissent jamais sortir de DioException.
AppFailure toFailure(DioException e) {
  final data = e.response?.data;
  final error = data is Map ? data['error'] : null;
  final message =
      (error is Map ? error['message'] : null) as String? ??
      'Erreur inattendue du serveur.';
  final code = (error is Map ? error['code'] : null) as String?;
  final details = error is Map ? error['details'] : null;
  switch (e.type) {
    case DioExceptionType.connectionError:
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return const NetworkFailure();
    default:
      return switch (e.response?.statusCode) {
        null => const NetworkFailure(),
        401 => UnauthorizedFailure(message),
        409 => ConflictFailure(message, code: code),
        413 => ValidationFailure(message, const {
          'photo': 'Photo trop lourde (500 Ko maximum).',
        }),
        422 => ValidationFailure(
          message,
          details is Map
              ? details.map((k, v) => MapEntry('$k', '$v'))
              : const {},
        ),
        _ => ServerFailure(message),
      };
  }
}

/// Exécute un appel réseau et convertit ses erreurs en AppFailure.
Future<T> guardDio<T>(Future<T> Function() call) async {
  try {
    return await call();
  } on DioException catch (e) {
    throw toFailure(e);
  }
}
