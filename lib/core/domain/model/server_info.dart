class DovetailProject {
  final String id;
  final String title;

  const DovetailProject({required this.id, required this.title});
}

/// Capacités annoncées par l'API (`GET /config`).
class ServerInfo {
  final bool fakeIntegrations;
  final bool meetDiarization;
  final String? defaultProjectId;
  final int maxUploadBytes;
  final String visionModel;

  const ServerInfo({
    required this.fakeIntegrations,
    required this.meetDiarization,
    required this.defaultProjectId,
    required this.maxUploadBytes,
    required this.visionModel,
  });
}

/// Connexion à l'API : URL + jeton partagé.
class ApiSettings {
  final String baseUrl;
  final String token;

  const ApiSettings({required this.baseUrl, required this.token});

  static const empty = ApiSettings(baseUrl: '', token: '');

  /// `memory` : mode démo sans serveur (données simulées en mémoire).
  bool get isMemory => baseUrl == 'memory';
  bool get isConfigured => isMemory || (baseUrl.isNotEmpty && token.isNotEmpty);
}
