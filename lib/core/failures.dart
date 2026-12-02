/// Erreurs de l'application. Aucun import : utilisable dans les couches domain.
///
/// La classe est `sealed` : un `switch` sur une AppFailure doit traiter tous
/// les cas, sinon le compilateur refuse le code.
sealed class AppFailure implements Exception {
  const AppFailure(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Le serveur est injoignable (pas de réseau, délai dépassé).
final class NetworkFailure extends AppFailure {
  const NetworkFailure()
    : super('Impossible de joindre le serveur. Vérifiez votre connexion.');
}

/// Session absente, expirée ou identifiants refusés.
final class UnauthorizedFailure extends AppFailure {
  const UnauthorizedFailure(super.message);
}

/// Données refusées par le serveur (422, 413) : inutile de réessayer telles
/// quelles.
final class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message, [this.fields = const {}]);

  /// Message d'erreur par nom de champ.
  final Map<String, String> fields;
}

/// Conflit avec l'état du serveur (409) : créneau déjà pris, e-mail déjà
/// utilisé.
final class ConflictFailure extends AppFailure {
  const ConflictFailure(super.message, {this.code});

  final String? code;
}

/// Toute autre erreur du serveur (500…) : on peut réessayer plus tard.
final class ServerFailure extends AppFailure {
  const ServerFailure(super.message);
}
