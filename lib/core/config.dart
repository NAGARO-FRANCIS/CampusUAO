/// Adresse de l'API, fournie au lancement :
/// - Téléphone physique sur le réseau local Wi-Fi : http://192.168.1.55:3000
/// - Téléphone physique connecté en USB (avec adb reverse) : http://127.0.0.1:3000
/// - Émulateur Android : http://10.0.2.2:3000
const apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://192.168.1.11:3000',
);
