/// Dossier de rangement local, imbriquable (`parentId` null → racine).
class Folder {
  final String id;
  final String name;
  final String? parentId;

  /// Archivé : masqué des listes (ses sous-dossiers aussi), voir [FolderTree.isArchived].
  final bool archived;

  const Folder({required this.id, required this.name, this.parentId, this.archived = false});

  Folder copyWith({String? name, String? Function()? parentId, bool? archived}) => Folder(
    id: id,
    name: name ?? this.name,
    parentId: parentId == null ? this.parentId : parentId(),
    archived: archived ?? this.archived,
  );

  @override
  bool operator ==(Object other) =>
      other is Folder && other.id == id && other.name == name && other.parentId == parentId && other.archived == archived;

  @override
  int get hashCode => Object.hash(id, name, parentId, archived);
}
