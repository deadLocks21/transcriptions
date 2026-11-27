enum AuthErrorCode {
  accountNotFound,
  invalidOtp,
  otpExpired,
  invalidPhone,
  rateLimited,
  smsFailed,
  deviceAlreadyRegistered,
  network,

  /// Le serveur a répondu, mais pas comme l'API (page HTML, mauvais chemin) :
  /// symptôme d'une URL de serveur erronée.
  badServerUrl,
  unknown,
}

/// Erreur d'authentification, traduite depuis les codes d'erreur de l'API.
class AuthException implements Exception {
  final AuthErrorCode code;
  const AuthException(this.code);

  @override
  String toString() => 'AuthException($code)';
}
