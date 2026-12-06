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

  /// Comptes avec qui le dossier est partagé (propriétaire seulement).
  Future<List<FolderShare>> shares(String id);

  /// Partage en lecture (dossier, sous-dossiers et leurs appels) avec le compte
  /// de ce mobile (E.164) ; renvoie la liste à jour.
  Future<List<FolderShare>> share(String id, String phoneNumber);

  /// Retire le partage avec [userId] ; un invité passe son propre identifiant pour quitter le dossier.
  Future<void> unshare(String id, String userId);
}
