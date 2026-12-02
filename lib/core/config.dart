import 'package:flutter/foundation.dart';

/// Adresse de l'API, fournie au lancement :
/// - Navigateur sur l'ordinateur du serveur : http://localhost:3000
/// - Téléphone physique sur le réseau local Wi-Fi : http://192.168.1.55:3000
/// - Téléphone physique connecté en USB (avec adb reverse) : http://127.0.0.1:3000
/// - Émulateur Android : http://10.0.2.2:3000
const _apiUrlOverride = String.fromEnvironment('API_URL');

final apiUrl = _apiUrlOverride.isNotEmpty
    ? _apiUrlOverride
    : kIsWeb
    ? 'http://localhost:3000'
    : 'http://192.168.1.55:3000';
