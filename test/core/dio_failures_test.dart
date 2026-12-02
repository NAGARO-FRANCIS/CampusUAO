import 'package:campus_uao/core/network/dio_failures.dart';
import 'package:campus_uao/core/failures.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _bad(int status, Map<String, dynamic> body) {
  final options = RequestOptions(path: '/x');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: options, statusCode: status, data: body),
  );
}

void main() {
  test('erreur de connexion -> NetworkFailure', () {
    final e = DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: DioExceptionType.connectionError,
    );
    expect(toFailure(e), isA<NetworkFailure>());
  });
  test('délai dépassé -> NetworkFailure', () {
    final e = DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: DioExceptionType.receiveTimeout,
    );
    expect(toFailure(e), isA<NetworkFailure>());
  });
  test('409 -> ConflictFailure avec le code et le message du serveur', () {
    final f = toFailure(
      _bad(409, {
        'error': {'code': 'SLOT_TAKEN', 'message': 'Créneau déjà pris.'},
      }),
    );
    expect(f, isA<ConflictFailure>());
    expect((f as ConflictFailure).code, 'SLOT_TAKEN');
    expect(f.message, 'Créneau déjà pris.');
  });
  test('422 -> ValidationFailure avec un message par champ', () {
    final f = toFailure(
      _bad(422, {
        'error': {
          'code': 'VALIDATION_ERROR',
          'message': 'Certains champs sont invalides.',
          'details': {
            'email': 'Adresse e-mail invalide.',
            'password': 'Trop court.',
          },
        },
      }),
    );
    expect(f, isA<ValidationFailure>());
    expect((f as ValidationFailure).fields, {
      'email': 'Adresse e-mail invalide.',
      'password': 'Trop court.',
    });
  });
  test('413 -> ValidationFailure (ne doit pas être réessayé)', () {
    final f = toFailure(
      _bad(413, {
        'error': {'code': 'PHOTO_TOO_LARGE', 'message': 'Trop lourde.'},
      }),
    );
    expect(f, isA<ValidationFailure>());
  });
  test('401 -> UnauthorizedFailure ; 500 -> ServerFailure', () {
    expect(
      toFailure(
        _bad(401, {
          'error': {'code': 'INVALID_CREDENTIALS', 'message': 'Non.'},
        }),
      ),
      isA<UnauthorizedFailure>(),
    );
    expect(
      toFailure(
        _bad(500, {
          'error': {'code': 'INTERNAL_ERROR', 'message': 'Oups.'},
        }),
      ),
      isA<ServerFailure>(),
    );
  });
  test('guardDio convertit les DioException', () async {
    expect(
      () => guardDio<void>(
        () => throw DioException(
          requestOptions: RequestOptions(path: '/x'),
          type: DioExceptionType.connectionError,
        ),
      ),
      throwsA(isA<NetworkFailure>()),
    );
  });
}
