abstract interface class AuthApi {
  Future<AuthSession> login({
    required String username,
    required String password,
  });

  Future<RegistrationReceipt> register({
    required String displayName,
    required String username,
    required String password,
  });

  Future<AuthUser> currentUser();

  Future<void> logout();
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.roles,
    this.avatarPath,
  });

  final int id;
  final String username;
  final String displayName;
  final String? avatarPath;
  final List<String> roles;
}

class AuthSession {
  const AuthSession({
    required this.user,
    required this.accessToken,
    required this.expiresAt,
  });

  final AuthUser user;
  final String accessToken;
  final DateTime expiresAt;
}

class RegistrationReceipt {
  const RegistrationReceipt({required this.displayName, required this.message});

  final String displayName;
  final String message;
}

class AuthApiException implements Exception {
  const AuthApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
