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

/// Usage réglable d'un modèle Claude côté serveur.
enum ModelKind { assistant, vision, titles }

/// Modèle en vigueur pour un usage, et valeur du `.env` du serveur.
class ServerModel {
  final String value;

  /// Valeur du `.env`, reprise quand on efface le réglage.
  final String fallback;

  const ServerModel({required this.value, required this.fallback});

  bool get isDefault => value == fallback;
}

/// Modèle proposé au réglage, tel que le serveur le liste.
class ModelChoice {
  final String id;
  final String name;

  const ModelChoice({required this.id, required this.name});
}

/// Modèles Claude du serveur (`GET /settings/models`) : un seul réglage pour
/// tous les comptes, avec qui l'a changé en dernier.
class ServerModels {
  final Map<ModelKind, ServerModel> byKind;

  /// Modèles proposés au choix (liste d'Anthropic, ou liste de secours du
  /// serveur). Un modèle réglé en fait toujours partie.
  final List<ModelChoice> available;
  final DateTime? updatedAt;
  final String? updatedBy;

  const ServerModels({
    required this.byKind,
    this.available = const [],
    this.updatedAt,
    this.updatedBy,
  });

  ServerModel operator [](ModelKind kind) => byKind[kind] ?? const ServerModel(value: '', fallback: '');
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
