/// Dossier de rangement local, imbriquable (`parentId` null → racine).
///
/// Chaque dossier a un propriétaire. Un dossier partagé avec le compte
/// ([isOwner] faux) est en lecture seule ; s'il est partagé sans son parent,
/// il apparaît à la racine.
class Folder {
  final String id;
  final String name;
  final String? parentId;

  /// Archivé : masqué des listes (ses sous-dossiers aussi), voir [FolderTree.isArchived].
  final bool archived;

  /// Le compte connecté est propriétaire : il peut le modifier, y ranger et le partager.
  final bool isOwner;

  /// Nom du propriétaire (affiché sur un dossier partagé avec le compte).
  final String? ownerName;

  /// Nombre de comptes avec qui le dossier est partagé directement (propriétaire seulement).
  final int sharedWith;

  const Folder({
    required this.id,
    required this.name,
    this.parentId,
    this.archived = false,
    this.isOwner = true,
    this.ownerName,
    this.sharedWith = 0,
  });

  Folder copyWith({String? name, String? Function()? parentId, bool? archived, int? sharedWith}) => Folder(
    id: id,
    name: name ?? this.name,
    parentId: parentId == null ? this.parentId : parentId(),
    archived: archived ?? this.archived,
    isOwner: isOwner,
    ownerName: ownerName,
    sharedWith: sharedWith ?? this.sharedWith,
  );

  @override
  bool operator ==(Object other) =>
      other is Folder &&
      other.id == id &&
      other.name == name &&
      other.parentId == parentId &&
      other.archived == archived &&
      other.isOwner == isOwner &&
      other.ownerName == ownerName &&
      other.sharedWith == sharedWith;

  @override
  int get hashCode => Object.hash(id, name, parentId, archived, isOwner, ownerName, sharedWith);
}

/// Compte avec qui un dossier est partagé (en lecture).
class FolderShare {
  final String userId;
  final String name;
  final String phoneNumber;

  const FolderShare({required this.userId, required this.name, required this.phoneNumber});
}
