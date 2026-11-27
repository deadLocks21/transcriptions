import 'package:transcriptions/core/domain/model/phone_number.dart';
import 'package:transcriptions/core/domain/model/session.dart';

/// Port d'authentification par code SMS. Pas d'inscription : les comptes sont
/// créés côté serveur (`bun run user:create`). Erreurs : [AuthException].
abstract interface class AuthRepository {
  /// Envoie un code par SMS ; renvoie son échéance. `accountNotFound` si le
  /// numéro n'a pas de compte.
  Future<DateTime> requestOtp(PhoneNumber phone);

  /// Vérifie le code et ouvre une session rattachée à [device].
  Future<Session> verifyOtp({required PhoneNumber phone, required String code, required Device device});

  /// Détache l'appareil côté serveur (au mieux : l'échec n'empêche pas la déconnexion locale).
  Future<void> logout();
}
