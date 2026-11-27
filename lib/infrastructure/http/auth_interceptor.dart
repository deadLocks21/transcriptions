import 'package:dio/dio.dart';
import 'package:transcriptions/core/domain/model/session.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';

/// Routes publiques : pas de session à joindre.
const _publicPaths = {'/auth/request-otp', '/auth/verify-otp'};

/// Ajoute `Authorization: Bearer <jwt>` et `X-Device-Id` ; la session est lue
/// paresseusement (connexion / déconnexion prises en compte sans recréer le
/// client).
///
/// Signale aussi tout `401 invalid_token` (JWT expiré, appareil révoqué) via
/// [onUnauthorized], pour redemander un code plutôt que de garder une session morte.
class AuthInterceptor extends Interceptor {
  final Session? Function() _session;
  final void Function()? _onUnauthorized;

  AuthInterceptor({required Session? Function() session, void Function()? onUnauthorized})
      : _session = session,
        _onUnauthorized = onUnauthorized;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final session = _publicPaths.contains(options.path) ? null : _session();
    if (session != null) {
      options.headers['Authorization'] = 'Bearer ${session.jwt}';
      options.headers['X-Device-Id'] = session.device.id;
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // `/auth/*` exclu : `verify-otp` répond aussi 401 (`invalid_otp`), une
    // erreur de saisie, pas une session morte.
    if (!err.requestOptions.path.startsWith('/auth/') &&
        err.response?.statusCode == 401 &&
        readErrorCode(err.response) == 'invalid_token') {
      _onUnauthorized?.call();
    }
    handler.next(err);
  }
}

/// Code de l'enveloppe d'erreur `{ error: { code } }`.
String? readErrorCode(Response<dynamic>? response) {
  final data = response?.data;
  if (data is Map && data['error'] is Map) return (data['error'] as Map)['code'] as String?;
  return null;
}

/// Traduit une erreur Dio en [ApiException] (code de l'enveloppe d'erreur API).
ApiException toApiException(Object error) {
  if (error is ApiException) return error;
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['error'] is Map) {
      final e = (data['error'] as Map).cast<String, dynamic>();
      return ApiException(
        e['code'] as String? ?? 'error',
        message: e['message'] as String?,
        status: error.response?.statusCode,
      );
    }
    if (error.response == null) {
      return const ApiException('network_error', message: 'Serveur injoignable');
    }
    return ApiException('http_${error.response?.statusCode}', status: error.response?.statusCode);
  }
  return ApiException('error', message: error.toString());
}
