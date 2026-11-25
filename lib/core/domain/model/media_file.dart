/// Fichier local à envoyer, lu en flux (jamais chargé entièrement en mémoire
/// sur desktop/mobile). Abstraction pure Dart : l'infrastructure l'adapte
/// depuis le sélecteur de fichiers ou le glisser-déposer.
abstract interface class MediaFile {
  String get name;
  int get size;
  String get mimeType;

  Stream<List<int>> openRead();

  /// Exécute [body] avec l'accès au fichier (bac à sable macOS).
  Future<T> withAccess<T>(Future<T> Function() body);
}
