import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transcriptions/core/application/session_state.dart';
import 'package:transcriptions/core/domain/exceptions/auth_exception.dart';
import 'package:transcriptions/core/domain/model/phone_number.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/model/session.dart';
import 'package:transcriptions/core/domain/services/auth.repository.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/settings/shared_prefs_settings_repository.dart';

import '../support/demo_session.dart';

/// Auth scriptée : compte les SMS, échoue à la demande.
class _FakeAuth implements AuthRepository {
  int otpRequests = 0;
  AuthErrorCode? failRequest;
  bool loggedOut = false;

  @override
  Future<DateTime> requestOtp(PhoneNumber phone) async {
    otpRequests++;
    if (failRequest != null) throw AuthException(failRequest!);
    return DateTime.now().add(const Duration(minutes: 5));
  }

  @override
  Future<Session> verifyOtp({required PhoneNumber phone, required String code, required Device device}) async =>
      Session(
        jwt: 'jwt-2',
        user: User(id: 'u', firstName: 'A', lastName: 'B', phoneNumber: phone.e164),
        device: device,
      );

  @override
  Future<void> logout() async => loggedOut = true;
}

Future<(ProviderContainer, _FakeAuth)> _container() async {
  final auth = _FakeAuth();
  final container = ProviderContainer(overrides: [
    settingsRepositoryProvider.overrideWithValue(InMemorySettingsRepository(const ApiSettings(baseUrl: 'http://x'))),
    sessionRepositoryProvider.overrideWithValue(demoSessionRepository()),
    authRepositoryProvider.overrideWithValue(auth),
  ]);
  addTearDown(container.dispose);
  await bootstrap(container);
  return (container, auth);
}

void main() {
  test('PhoneNumber normalise la saisie française', () {
    expect(PhoneNumber.parse('06 12 34 56 78').e164, '+33612345678');
    expect(PhoneNumber.parse('+33 7 00.00.00.01').e164, '+33700000001');
    expect(PhoneNumber.parse('+33612345678').display, '06 12 34 56 78');
    expect(PhoneNumber.isValid('01 23 45 67 89'), isFalse);
  });

  test('vrai graphe de providers (API, sans surcharge de l’auth) : pas de dépendance circulaire', () async {
    final container = ProviderContainer(overrides: [
      // Port fermé : refus immédiat, la requête part bien par le client Dio.
      settingsRepositoryProvider.overrideWithValue(
          InMemorySettingsRepository(const ApiSettings(baseUrl: 'http://127.0.0.1:9'))),
      sessionRepositoryProvider.overrideWithValue(demoSessionRepository()),
    ]);
    addTearDown(container.dispose);
    await bootstrap(container);
    container.read(sessionControllerProvider.notifier).cancel();
    await expectLater(
      container.read(sessionControllerProvider.notifier).requestOtp('0612345678'),
      throwsA(isA<AuthException>().having((e) => e.code, 'code', AuthErrorCode.network)),
    );
  });

  test('session persistée restaurée au démarrage', () async {
    final (container, _) = await _container();
    expect(container.read(sessionControllerProvider), isA<Authenticated>());
    expect(container.read(currentSessionProvider)?.jwt, 'demo.jwt');
  });

  test('session expirée : un seul SMS même si plusieurs requêtes prennent un 401', () async {
    final (container, auth) = await _container();
    final controller = container.read(sessionControllerProvider.notifier);
    await Future.wait([controller.expire(), controller.expire(), controller.expire()]);
    expect(auth.otpRequests, 1);
    final state = container.read(sessionControllerProvider);
    expect(state, isA<OtpRequested>());
    expect((state as OtpRequested).reason, OtpReason.sessionExpired);
    expect(state.phone.e164, '+33612345678');
    expect(await container.read(sessionRepositoryProvider).read(), isNull);

    await controller.verifyOtp('123456');
    expect(container.read(currentSessionProvider)?.jwt, 'jwt-2');
  });

  test('renvoi impossible après expiration : erreur affichée, « Réessayer » relance', () async {
    final (container, auth) = await _container();
    auth.failRequest = AuthErrorCode.rateLimited;
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.expire();
    final state = container.read(sessionControllerProvider);
    expect(state, isA<SessionExpired>());
    expect((state as SessionExpired).error, AuthErrorCode.rateLimited);

    auth.failRequest = null;
    await controller.retryExpiredOtp();
    expect(container.read(sessionControllerProvider), isA<OtpRequested>());
    expect(auth.otpRequests, 2);
  });

  test('déconnexion : détache l’appareil côté serveur et oublie la session', () async {
    final (container, auth) = await _container();
    await container.read(sessionControllerProvider.notifier).logout();
    expect(auth.loggedOut, isTrue);
    expect(container.read(sessionControllerProvider), isA<Anonymous>());
    expect(await container.read(sessionRepositoryProvider).read(), isNull);
  });

  group('AuthInterceptor', () {
    const session = Session(
      jwt: 'tok',
      user: User(id: 'u', firstName: 'A', lastName: 'B', phoneNumber: '+33612345678'),
      device: Device(id: 'dev-1'),
    );

    Future<(Map<String, dynamic>, int)> run(String path, {int status = 200, String? code}) async {
      var unauthorized = 0;
      late Map<String, dynamic> sent;
      final dio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..interceptors.add(AuthInterceptor(session: () => session, onUnauthorized: () => unauthorized++))
        ..httpClientAdapter = _StubAdapter((options) {
          sent = options.headers;
          return (status, code == null ? '{}' : '{"error":{"code":"$code"}}');
        });
      try {
        await dio.get<dynamic>(path);
      } on DioException {
        // attendu pour les 4xx
      }
      return (sent, unauthorized);
    }

    test('joint JWT et appareil, sauf sur les routes de connexion', () async {
      final (headers, _) = await run('/calls');
      expect(headers['Authorization'], 'Bearer tok');
      expect(headers['X-Device-Id'], 'dev-1');
      final (public, _) = await run('/auth/request-otp');
      expect(public.containsKey('Authorization'), isFalse);
    });

    test('401 invalid_token → session expirée ; 401 invalid_otp sur /auth → non', () async {
      expect((await run('/calls', status: 401, code: 'invalid_token')).$2, 1);
      expect((await run('/auth/verify-otp', status: 401, code: 'invalid_otp')).$2, 0);
      expect((await run('/calls', status: 404, code: 'not_found')).$2, 0);
    });
  });
}

class _StubAdapter implements HttpClientAdapter {
  final (int, String) Function(RequestOptions) respond;
  _StubAdapter(this.respond);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    final (status, body) = respond(options);
    return ResponseBody.fromString(body, status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}
