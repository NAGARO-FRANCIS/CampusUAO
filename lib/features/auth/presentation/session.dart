import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/db/app_database.dart';
import '../../../core/failures.dart';
import '../data/auth_repository.dart';
import '../domain/user.dart';

/// La session de l'application : null = personne n'est connecté.
class Session extends AsyncNotifier<User?> {
  @override
  Future<User?> build() async {
    // Au démarrage : restaurer la session si des jetons sont enregistrés.
    final repo = ref.read(authRepositoryProvider);
    if (!await repo.hasSession()) return null;
    try {
      return await repo.me();
    } on NetworkFailure {
      return repo
          .cachedUser(); // hors ligne : on démarre avec l'utilisateur mémorisé
    } on ServerFailure {
      return repo.cachedUser();
    } on UnauthorizedFailure {
      return null; // jeton de renouvellement refusé : il faut se reconnecter
    }
  }

  /// Lance une AppFailure en cas d'échec : l'écran affiche l'erreur.
  ///
  /// On ne passe PAS la session en AsyncLoading pendant la connexion : le routeur
  /// redirigerait vers l'écran de démarrage et le formulaire serait perdu.
  Future<void> login(String email, String password) async {
    final user = await ref.read(authRepositoryProvider).login(email, password);
    state = AsyncData(user);
  }

  Future<void> register({
    required String email,
    required String password,
    required String fullName,
    String? group,
  }) async {
    final user = await ref
        .read(authRepositoryProvider)
        .register(
          email: email,
          password: password,
          fullName: fullName,
          group: group,
        );
    state = AsyncData(user);
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    // Les réservations et la file appartiennent à cet utilisateur : on les
    // efface (le cache public reste).
    await ref.read(databaseProvider).clearUserData();
    state = const AsyncData(null);
  }

  /// Appelé par l'intercepteur quand le renouvellement du jeton est refusé.
  void expired() => state = const AsyncData(null);
}

final sessionProvider = AsyncNotifierProvider<Session, User?>(Session.new);
