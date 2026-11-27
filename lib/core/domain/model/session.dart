/// Compte, identifié par son numéro de mobile (connexion par code SMS).
class User {
  final String id;
  final String firstName;
  final String lastName;
  final String phoneNumber;

  const User({required this.id, required this.firstName, required this.lastName, required this.phoneNumber});

  String get fullName => '$firstName $lastName'.trim();
}

/// Appareil : UUID généré au premier lancement, envoyé en `X-Device-Id`.
/// Le serveur rattache la session à cet appareil (déconnexion = révocation).
class Device {
  final String id;
  final String? name;

  const Device({required this.id, this.name});
}

/// Session authentifiée persistée : JWT + compte + appareil.
class Session {
  final String jwt;
  final User user;
  final Device device;

  const Session({required this.jwt, required this.user, required this.device});
}
