import 'package:dio/dio.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';

/// Ajoute `Authorization: Bearer <jeton>` ; le jeton est lu paresseusement
/// (changement de réglages pris en compte sans recréer le client).
class AuthInterceptor extends Interceptor {
  final String Function() _token;

  AuthInterceptor(this._token);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _token();
    if (token.isNotEmpty) options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }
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
