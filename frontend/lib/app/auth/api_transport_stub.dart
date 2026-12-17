import 'api_transport.dart';

class BrowserApiTransport implements ApiTransport {
  const BrowserApiTransport();

  @override
  Future<ApiTransportResponse> send({
    required Uri uri,
    required String method,
    Map<String, Object?>? body,
    String? bearerToken,
  }) {
    return Future.error(const ApiNetworkException());
  }
}

class BrowserAuthTokenStorage implements AuthTokenStorage {
  String? _token;

  @override
  String? read() => _token;

  @override
  void write(String token) => _token = token;

  @override
  void clear() => _token = null;
}
