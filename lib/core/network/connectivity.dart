import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// true si le téléphone a un réseau.
// C'est une indication : seule une requête réussie prouve
// que le serveur est réellement joignable.

final isOnlineProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();

  bool online(List<ConnectivityResult> results) {
    return !results.contains(ConnectivityResult.none);
  }

  // Vérifier la connexion actuelle.
  yield online(await connectivity.checkConnectivity());

  // Écouter les changements de connexion.
  yield* connectivity.onConnectivityChanged.map(online);
});