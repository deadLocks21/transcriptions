import 'dart:typed_data';

/// Enregistre un fichier là où l'utilisateur le choisit.
abstract interface class FileSaver {
  /// Chemin choisi, ou null si l'utilisateur annule (ou sur le web : téléchargement direct).
  Future<String?> save(String fileName, Uint8List bytes, {required String extension});
}
