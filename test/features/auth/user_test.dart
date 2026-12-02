import 'package:campus_uao/features/auth/domain/user.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const json = {
    'id': 'usr-etu1',
    'email': 'etudiant1@campus-uao.ci',
    'fullName': 'Awa Koné',
    'role': 'student',
    'group': 'M2-INFO',
  };

  test('fromJson lit la réponse de GET /users/me', () {
    final u = User.fromJson(json);
    expect(u.fullName, 'Awa Koné');
    expect(u.isAdmin, isFalse);
  });

  test('toJson redonne le même JSON', () {
    expect(User.fromJson(json).toJson(), json);
  });

  test('égalité par valeur et copyWith (générés par freezed)', () {
    final u = User.fromJson(json);
    expect(u, User.fromJson(json));
    expect(u.copyWith(role: 'admin').isAdmin, isTrue);
  });

  test('le groupe est facultatif', () {
    final admin = User.fromJson({...json, 'role': 'admin', 'group': null});
    expect(admin.group, isNull);
  });
}
