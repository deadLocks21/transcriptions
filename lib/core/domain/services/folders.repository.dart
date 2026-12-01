import 'package:transcriptions/core/domain/model/folder.dart';

/// Port d'accès aux dossiers de rangement (côté serveur, pas sur kDrive).
abstract interface class FoldersRepository {
  Future<List<Folder>> list();

  /// À la racine si [parentId] est null.
  Future<Folder> create(String name, {String? parentId});
  Future<Folder> rename(String id, String name);

  /// Déplace sous [parentId] (null → racine) ; refusé dans soi-même ou un descendant.
  Future<Folder> move(String id, String? parentId);

  /// Archive (masque des listes) ou désarchive le dossier ; ses sous-dossiers suivent.
  Future<Folder> setArchived(String id, bool archived);

  /// Supprime le dossier et ses sous-dossiers ; les appels restent, seul le rangement disparaît.
  Future<void> delete(String id);
}
