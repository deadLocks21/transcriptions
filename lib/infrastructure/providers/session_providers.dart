import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/application/session_state.dart';
import 'package:transcriptions/core/domain/exceptions/auth_exception.dart';
import 'package:transcriptions/core/domain/model/phone_number.dart';
import 'package:transcriptions/core/domain/model/session.dart';
import 'package:transcriptions/core/domain/services/auth.repository.dart';
import 'package:transcriptions/core/domain/services/session.repository.dart';
import 'package:transcriptions/infrastructure/auth/dio_auth_repository.dart';
import 'package:transcriptions/infrastructure/auth/in_memory_auth_repository.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/session/shared_prefs_session_repository.dart';

part 'session_providers.g.dart';

@Riverpod(keepAlive: true)
SessionRepository sessionRepository(Ref ref) => SharedPrefsSessionRepository();

/// `memory` → auth de démo (code 000000), sinon l'API.
@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) {
  final settings = ref.watch(apiSettingsControllerProvider).value;
  if (settings?.isMemory ?? false) return InMemoryAuthRepository();
  return DioAuthRepository(ref.watch(dioProvider));
}

/// Machine d'états [SessionState] (cf. redirection du router).
@Riverpod(keepAlive: true)
class SessionController extends _$SessionController {
  @override
  SessionState build() => const Anonymous();

  /// Restaure la session persistée (démarrage).
  Future<void> restore() async {
    final session = await ref.read(sessionRepositoryProvider).read();
    state = session != null ? Authenticated(session) : const Anonymous();
  }

  /// Envoie un code par SMS. Lève [AuthException] (dont `accountNotFound` :
  /// pas d'inscription depuis l'app).
  Future<void> requestOtp(String rawPhone, {OtpReason reason = OtpReason.login}) async {
    final PhoneNumber phone;
    try {
      phone = PhoneNumber.parse(rawPhone);
    } on FormatException {
      throw const AuthException(AuthErrorCode.invalidPhone);
    }
    final expiresAt = await ref.read(authRepositoryProvider).requestOtp(phone);
    state = OtpRequested(phone: phone, expiresAt: expiresAt, reason: reason);
  }

  /// Vérifie le code et ouvre la session. Lève [AuthException] sinon.
  Future<void> verifyOtp(String code) async {
    final current = state;
    if (current is! OtpRequested) return;
    final sessions = ref.read(sessionRepositoryProvider);
    final device = await sessions.readOrCreateDevice();
    final session = await ref.read(authRepositoryProvider).verifyOtp(phone: current.phone, code: code, device: device);
    await sessions.write(session);
    state = Authenticated(session);
  }

  /// Le serveur a refusé la session (401 `invalid_token`) : on l'oublie et on
  /// renvoie un code au même numéro, il ne reste qu'à le saisir.
  ///
  /// Sortir tout de suite d'[Authenticated] sert de garde : les autres requêtes
  /// en vol qui prennent aussi un 401 n'envoient pas de second SMS (quota de
  /// 3 / 15 min côté serveur).
  Future<void> expire() async {
    final current = state;
    if (current is! Authenticated) return;
    final PhoneNumber phone;
    try {
      phone = PhoneNumber.parse(current.session.user.phoneNumber);
    } on FormatException {
      await ref.read(sessionRepositoryProvider).clear();
      state = const Anonymous();
      return;
    }
    state = SessionExpired(phone);
    await ref.read(sessionRepositoryProvider).clear();
    await _resend(phone);
  }

  /// Relance l'envoi du code après un échec dans [expire].
  Future<void> retryExpiredOtp() async {
    final current = state;
    if (current is! SessionExpired) return;
    state = SessionExpired(current.phone);
    await _resend(current.phone);
  }

  Future<void> _resend(PhoneNumber phone) async {
    try {
      await requestOtp(phone.e164, reason: OtpReason.sessionExpired);
    } on AuthException catch (e) {
      if (state is SessionExpired) state = SessionExpired(phone, error: e.code);
    }
  }

  /// Retour à la saisie du numéro.
  void cancel() => state = const Anonymous();

  Future<void> logout() async {
    if (state is Authenticated) await ref.read(authRepositoryProvider).logout();
    await ref.read(sessionRepositoryProvider).clear();
    state = const Anonymous();
  }
}

/// Session courante (`null` hors connexion).
@Riverpod(keepAlive: true)
Session? currentSession(Ref ref) {
  final state = ref.watch(sessionControllerProvider);
  return state is Authenticated ? state.session : null;
}

/// Démarrage : réglages puis session, avant le premier rendu (le router sait où aller).
Future<void> bootstrap(ProviderContainer container) async {
  await container.read(apiSettingsControllerProvider.future);
  await container.read(sessionControllerProvider.notifier).restore();
}
