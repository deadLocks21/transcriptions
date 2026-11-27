import 'package:dio/dio.dart';
import 'package:transcriptions/core/domain/exceptions/auth_exception.dart';
import 'package:transcriptions/core/domain/model/phone_number.dart';
import 'package:transcriptions/core/domain/model/session.dart';
import 'package:transcriptions/core/domain/services/auth.repository.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';

class DioAuthRepository implements AuthRepository {
  final Dio _dio;
  DioAuthRepository(this._dio);

  @override
  Future<DateTime> requestOtp(PhoneNumber phone) async {
    try {
      final res = await _dio.post<dynamic>('/auth/request-otp', data: {'phone_number': phone.e164});
      return DateTime.parse(_requireJson(res)['expires_at'] as String);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<Session> verifyOtp({required PhoneNumber phone, required String code, required Device device}) async {
    try {
      final res = await _dio.post<dynamic>('/auth/verify-otp', data: {
        'phone_number': phone.e164,
        'code': code,
        'device_id': device.id,
        if (device.name != null) 'device_name': device.name,
      });
      final json = _requireJson(res);
      final u = json['user'] as Map<String, dynamic>;
      final d = json['device'] as Map<String, dynamic>;
      return Session(
        jwt: json['jwt'] as String,
        user: User(
          id: u['id'] as String,
          firstName: u['first_name'] as String,
          lastName: u['last_name'] as String,
          phoneNumber: u['phone_number'] as String,
        ),
        device: Device(id: d['id'] as String, name: d['name'] as String?),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _dio.post<dynamic>('/auth/logout');
    } on DioException {
      // Serveur injoignable ou session déjà révoquée : la déconnexion locale suffit.
    }
  }

  /// Un 2xx non JSON (page HTML d'un proxy, SPA en catch-all) : ce n'est pas l'API.
  Map<String, dynamic> _requireJson(Response<dynamic> response) {
    final data = response.data;
    if (data is! Map<String, dynamic>) throw const AuthException(AuthErrorCode.badServerUrl);
    return data;
  }

  AuthException _mapError(DioException e) {
    final data = e.response?.data;
    if (data is String && data.trim().isNotEmpty) return const AuthException(AuthErrorCode.badServerUrl);
    if (e.response == null) return const AuthException(AuthErrorCode.network);
    return switch (readErrorCode(e.response)) {
      'account_not_found' => const AuthException(AuthErrorCode.accountNotFound),
      'invalid_otp' => const AuthException(AuthErrorCode.invalidOtp),
      'otp_expired' => const AuthException(AuthErrorCode.otpExpired),
      'invalid_phone_format' => const AuthException(AuthErrorCode.invalidPhone),
      'rate_limited' => const AuthException(AuthErrorCode.rateLimited),
      'sms_failed' => const AuthException(AuthErrorCode.smsFailed),
      'device_already_registered' => const AuthException(AuthErrorCode.deviceAlreadyRegistered),
      'not_found' => const AuthException(AuthErrorCode.badServerUrl),
      _ => const AuthException(AuthErrorCode.unknown),
    };
  }
}
