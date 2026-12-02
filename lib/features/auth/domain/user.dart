import 'package:freezed_annotation/freezed_annotation.dart';

// Fichiers produits par build_runner à partir de celui-ci :
part 'user.freezed.dart'; // ==, hashCode, toString, copyWith
part 'user.g.dart'; // fromJson / toJson

/// L'utilisateur tel que le renvoie l'API (GET /users/me).
@freezed
abstract class User with _$User {
  const factory User({
    required String id,
    required String email,
    required String fullName,
    required String role, // 'student' ou 'admin'
    String? group, // nullable : l'administrateur n'a pas de groupe
  }) = _User;

  // Constructeur privé : permet d'ajouter des méthodes et getters à la classe.
  const User._();

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);

  bool get isAdmin => role == 'admin';
}
