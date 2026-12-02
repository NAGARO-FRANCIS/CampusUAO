/// Règles de validation des formulaires, identiques à celles du serveur.
abstract final class Validators {
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'E-mail obligatoire.';
    if (!_email.hasMatch(v)) return 'Adresse e-mail invalide.';
    return null;
  }

  static String? newPassword(String? value) {
    final v = value ?? '';
    if (v.length < 8) return 'Au moins 8 caractères.';
    if (!RegExp('[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
      return 'Au moins une lettre et un chiffre.';
    }
    return null;
  }

  static String? required(
    String? value, {
    String message = 'Champ obligatoire.',
  }) => (value == null || value.trim().isEmpty) ? message : null;
  static String? minLength(String? value, int min) =>
      (value?.trim().length ?? 0) < min ? 'Au moins $min caractères.' : null;
}
