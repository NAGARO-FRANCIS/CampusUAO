import 'package:campus_uao/core/network/auth_interceptor.dart';
import 'package:campus_uao/features/auth/data/token_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import '../helpers/fake_adapter.dart';
void main() {
late ScriptedAdapter adapter;
late Dio dio;
late TokenStorage storage;
late int refreshCalls;
late bool sessionExpired;
setUp(() {
FlutterSecureStorage.setMockInitialValues({'access_token': 'old',
'refresh_token': 'r1'});
storage = TokenStorage(const FlutterSecureStorage());
refreshCalls = 0;
sessionExpired = false;
adapter = ScriptedAdapter((o) {
if (o.path == '/auth/refresh') {
refreshCalls++;
return jsonResponse({'accessToken': 'new', 'refreshToken': 'r2'});
}
if (o.headers['Authorization'] == 'Bearer new') return
jsonResponse({'ok': true});
return errorResponse(401, 'TOKEN_EXPIRED');
});
dio = fakeDio(adapter);
dio.interceptors.add(AuthInterceptor(
storage: storage,
dio: dio,
refreshDio: fakeDio(adapter),
onSessionExpired: () => sessionExpired = true,
));
});

test('ajoute le jeton à chaque requête', () async {
adapter.handler = (o) => jsonResponse({'ok': true});
await dio.get<dynamic>('/a');
expect(adapter.requests.single.headers['Authorization'], 'Bearer old');
});
test(
  'jeton expiré : renouvelle, enregistre les nouveaux jetons et rejoue la requête',
  () async {
final r = await dio.get<dynamic>('/a');
expect(r.statusCode, 200);
expect(refreshCalls, 1);
expect(await storage.accessToken, 'new');
expect(await storage.refreshToken, 'r2');
  },
);
test('deux requêtes en échec en même temps : un seul renouvellement', ()
async {
final results = await Future.wait([dio.get<dynamic>('/a'),
dio.get<dynamic>('/b'), dio.get<dynamic>('/c')]);
expect(results.every((r) => r.statusCode == 200), isTrue);
expect(refreshCalls, 1);
});
test('renouvellement refusé (401) : session terminée et jetons effacés', ()
async {
adapter.handler = (o) => o.path == '/auth/refresh'
? errorResponse(401, 'REFRESH_TOKEN_REUSED')
: errorResponse(401, 'TOKEN_EXPIRED');
await expectLater(dio.get<dynamic>('/a'), throwsA(isA<DioException>()));
expect(sessionExpired, isTrue);
expect(await storage.refreshToken, isNull);
});
test('réseau coupé pendant le renouvellement : la session est conservée',
() async {
adapter.handler = (o) => o.path == '/auth/refresh' ? offline(o) :
errorResponse(401, 'TOKEN_EXPIRED');
await expectLater(dio.get<dynamic>('/a'), throwsA(isA<DioException>()));
expect(sessionExpired, isFalse);
expect(await storage.refreshToken, 'r1');
});
test('autre 401 (identifiants refusés) : pas de renouvellement', () async {
adapter.handler = (o) => errorResponse(401, 'INVALID_CREDENTIALS');
await expectLater(dio.post<dynamic>('/auth/login'),
throwsA(isA<DioException>()));
expect(refreshCalls, 0);
});
test(
  'jeton renouvelé entre-temps par une autre requête : rejoue sans nouveau renouvellement',
  () async {
var first = true;
adapter.handler = (o) {
if (o.headers['Authorization'] == 'Bearer new') return
jsonResponse({'ok': true});
if (first) {
first = false;
// Pendant que cette requête était en route, une autre a déjà renouvelé les jetons.
storage.save(access: 'new', refresh: 'r2');
}
return errorResponse(401, 'TOKEN_EXPIRED');
};
final r = await dio.get<dynamic>('/a');
expect(r.statusCode, 200);
expect(
  refreshCalls,
  0,
); // aucun appel à /auth/refresh : r2 n'est pas « brûlé »
});
}
