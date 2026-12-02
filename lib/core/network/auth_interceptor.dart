import 'package:dio/dio.dart';
import '../../features/auth/data/token_storage.dart';

/// Ajoute le jeton d'accès et le renouvelle quand le serveur répond TOKEN_EXPIRED.
///
/// - Un seul renouvellement à la fois : le serveur révoque toute la session
///   si un même jeton de renouvellement est utilisé deux fois (rotation stricte).
/// - Renouvellement refusé (401) : la session est terminée.
/// - Renouvellement impossible faute de réseau : la session est conservée.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this.storage,
    required this.dio,
    required this.refreshDio,
    required this.onSessionExpired,
  });
  final TokenStorage storage;

  /// Instance qui porte cet intercepteur : sert à rejouer la requête.
  final Dio dio;

  /// Instance séparée, SANS cet intercepteur, pour appeler /auth/refresh.
  final Dio refreshDio;
  final void Function() onSessionExpired;

  /// Renouvellement en cours, partagé par toutes les requêtes qui échouent
  /// en même temps.
  Future<bool>? _refreshing;
  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await storage.accessToken;
    if (token != null) options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final data = err.response?.data;
    final error = data is Map ? data['error'] : null;
    final code = error is Map ? error['code'] : null;
    final alreadyRetried = err.requestOptions.extra['retried'] == true;
    if (err.response?.statusCode != 401 ||
        code != 'TOKEN_EXPIRED' ||
        alreadyRetried) {
      handler.next(err);
      return;
    }
    try {
      // Le jeton a peut-être déjà été renouvelé par une autre requête,
      // terminée entre-temps :
      // dans ce cas, on rejoue directement, sans nouveau renouvellement.
      final used = err.requestOptions.headers['Authorization'];
      final current = await storage.accessToken;
      final renewedMeanwhile = current != null && used != 'Bearer $current';
      if (!renewedMeanwhile) {
        _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
        final renewed = await _refreshing!;
        if (!renewed) {
          onSessionExpired();
          handler.next(err);
          return;
        }
      }
      final retry = err.requestOptions..extra['retried'] = true;
      handler.resolve(
        await dio.fetch<dynamic>(retry),
      ); // onRequest y remet le nouveau jeton
    } on DioException catch (e) {
      handler.next(
        e,
      ); // réseau coupé pendant le renouvellement : on garde la session
    }
  }

  /// true = jetons renouvelés ; false = refusé par le serveur (session terminée).
  Future<bool> _refresh() async {
    final refresh = await storage.refreshToken;
    if (refresh == null) return false;
    try {
      final r = await refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refresh},
      );
      await storage.save(
        access: r.data!['accessToken'] as String,
        refresh: r.data!['refreshToken'] as String,
      );
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await storage.clear();
        return false;
      }
      rethrow; // erreur réseau : ni succès ni déconnexion
    }
  }
}
