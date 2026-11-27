import 'package:transcriptions/core/domain/model/session.dart';

/// Persistance de la session (JWT + compte + appareil).
abstract interface class SessionRepository {
  Future<Session?> read();
  Future<void> write(Session session);

  /// Oublie la session, garde l'identifiant d'appareil.
  Future<void> clear();

  /// Identifiant d'appareil persistant, créé au premier appel.
  Future<Device> readOrCreateDevice();
}
