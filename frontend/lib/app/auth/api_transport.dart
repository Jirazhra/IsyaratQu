class ApiTransportResponse {
  const ApiTransportResponse({required this.statusCode, required this.body});

  final int statusCode;
  final String body;
}

class ApiNetworkException implements Exception {
  const ApiNetworkException();
}

abstract interface class ApiTransport {
  Future<ApiTransportResponse> send({
    required Uri uri,
    required String method,
    Map<String, Object?>? body,
    String? bearerToken,
  });
}

abstract interface class AuthTokenStorage {
  String? read();

  void write(String token);

  void clear();
}
