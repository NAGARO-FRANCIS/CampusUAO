import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
/// Faux réseau pour dio : chaque requête est enregistrée et reçoit la réponse
/// calculée par [handler]. Pour simuler une coupure, le handler lance
/// [offline].
class ScriptedAdapter implements HttpClientAdapter {
ScriptedAdapter(this.handler);
ResponseBody Function(RequestOptions options) handler;
final requests = <RequestOptions>[];
@override
Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>?
requestStream, Future<void>? cancelFuture) async {
requests.add(options);
return handler(options);
}
@override
void close({bool force = false}) {}
}
const _jsonHeaders = {
Headers.contentTypeHeader: [Headers.jsonContentType],
};
ResponseBody jsonResponse(Object? body, [int status = 200]) =>
ResponseBody.fromString(jsonEncode(body), status, headers: _jsonHeaders);
ResponseBody errorResponse(int status, String code, [String message =
'erreur']) =>
jsonResponse({'error': {'code': code, 'message': message}}, status);
Never offline(RequestOptions o) =>
throw DioException(requestOptions: o, type:
DioExceptionType.connectionError);
Dio fakeDio(ScriptedAdapter adapter) => Dio(BaseOptions(baseUrl:
'http://test'))..httpClientAdapter = adapter;
