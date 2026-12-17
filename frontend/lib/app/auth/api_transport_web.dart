import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'api_transport.dart';

@JS('window.fetch')
external JSPromise<_FetchResponse> _fetch(JSString url, JSAny? options);

@JS('JSON.parse')
external JSAny? _parseJson(JSString source);

@JS('window.sessionStorage')
external _SessionStorage get _sessionStorage;

@JS()
extension type _FetchResponse._(JSObject _) implements JSObject {
  external int get status;

  external JSPromise<JSString> text();
}

@JS()
extension type _SessionStorage._(JSObject _) implements JSObject {
  external JSString? getItem(JSString key);

  external void setItem(JSString key, JSString value);

  external void removeItem(JSString key);
}

class BrowserApiTransport implements ApiTransport {
  const BrowserApiTransport();

  @override
  Future<ApiTransportResponse> send({
    required Uri uri,
    required String method,
    Map<String, Object?>? body,
    String? bearerToken,
  }) async {
    final headers = <String, String>{};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (bearerToken != null) {
      headers['Authorization'] = 'Bearer $bearerToken';
    }

    final requestOptions = _parseJson(
      jsonEncode({
        'method': method,
        'headers': headers,
        if (body != null) 'body': jsonEncode(body),
        'credentials': 'omit',
        'cache': 'no-store',
      }).toJS,
    );

    try {
      final response = await _fetch(
        uri.toString().toJS,
        requestOptions,
      ).toDart.timeout(const Duration(seconds: 25));
      final responseBody = await response.text().toDart;
      return ApiTransportResponse(
        statusCode: response.status,
        body: responseBody.toDart,
      );
    } on TimeoutException {
      throw const ApiNetworkException();
    } on Object {
      throw const ApiNetworkException();
    }
  }
}

class BrowserAuthTokenStorage implements AuthTokenStorage {
  static const _key = 'isyaratqu.access_token';

  @override
  String? read() => _sessionStorage.getItem(_key.toJS)?.toDart;

  @override
  void write(String token) => _sessionStorage.setItem(_key.toJS, token.toJS);

  @override
  void clear() => _sessionStorage.removeItem(_key.toJS);
}
