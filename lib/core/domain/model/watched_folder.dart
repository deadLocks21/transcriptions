/// Dossier de l'appareil surveillé : ses nouveaux enregistrements sont proposés
/// à l'import (rien ne part sans confirmation).
class WatchedFolder {
  final String id;

  /// Libellé affiché (chemin court ou nom du dossier).
  final String label;

  /// Accès persistant propre à la plateforme : signet de sécurité (macOS),
  /// URI d'arborescence SAF (Android) ou chemin (autres ordinateurs).
  final String ref;

  /// Noms des fichiers déjà vus : présents à l'ajout, importés ou ignorés.
  final Set<String> known;

  const WatchedFolder({required this.id, required this.label, required this.ref, this.known = const {}});

  WatchedFolder withKnown(Iterable<String> names) =>
      WatchedFolder(id: id, label: label, ref: ref, known: {...known, ...names});

  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'ref': ref, 'known': known.toList()};

  static WatchedFolder fromJson(Map<String, dynamic> j) => WatchedFolder(
    id: j['id'] as String,
    label: j['label'] as String? ?? '',
    ref: j['ref'] as String,
    known: {...((j['known'] as List?) ?? const []).whereType<String>()},
  );
}

/// Fichier audio/vidéo trouvé dans un dossier surveillé.
class DetectedRecording {
  final String folderId;
  final String name;
  final int size;
  final DateTime modified;

  /// Chemin ou URI, selon la plateforme.
  final String location;

  const DetectedRecording({
    required this.folderId,
    required this.name,
    required this.size,
    required this.modified,
    required this.location,
  });
}
