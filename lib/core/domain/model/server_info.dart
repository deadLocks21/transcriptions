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

  /// Questions sur les transcriptions disponibles (clé Claude renseignée côté serveur).
  final bool assistant;

  /// Titres proposés au renommage, d'après la transcription (même clé Claude).
  final bool titles;

  const ServerInfo({
    required this.fakeIntegrations,
    required this.meetDiarization,
    required this.defaultProjectId,
    required this.maxUploadBytes,
    required this.visionModel,
    this.assistant = false,
    this.titles = false,
  });
}

/// Serveur auquel l'app se connecte (la connexion se fait ensuite par SMS).
class ApiSettings {
  final String baseUrl;

  const ApiSettings({required this.baseUrl});

  static const empty = ApiSettings(baseUrl: '');

  /// `memory` : mode démo sans serveur (données simulées en mémoire).
  bool get isMemory => baseUrl == 'memory';
  bool get isConfigured => baseUrl.isNotEmpty;
}
