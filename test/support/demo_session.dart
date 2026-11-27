import 'package:transcriptions/core/domain/model/session.dart';
import 'package:transcriptions/infrastructure/session/shared_prefs_session_repository.dart';

/// Session de démo déjà ouverte : les tests démarrent connectés.
InMemorySessionRepository demoSessionRepository() => InMemorySessionRepository(const Session(
      jwt: 'demo.jwt',
      user: User(id: 'demo-user', firstName: 'Compte', lastName: 'démo', phoneNumber: '+33612345678'),
      device: Device(id: 'test-device', name: 'test'),
    ));
