/// Dossier de rangement local, imbriquable (`parentId` null → racine).
class Folder {
  final String id;
  final String name;
  final String? parentId;

  const Folder({required this.id, required this.name, this.parentId});

  @override
  bool operator ==(Object other) =>
      other is Folder && other.id == id && other.name == name && other.parentId == parentId;

  @override
  int get hashCode => Object.hash(id, name, parentId);
}
