import 'package:transcriptions/core/application/services/folders.service.dart';
import 'package:transcriptions/core/domain/model/folder.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/core/domain/services/folders.repository.dart';

/// Doublure en mémoire, mêmes règles que le serveur (frères homonymes, boucles).
class InMemoryFoldersRepository implements FoldersRepository {
  static const demoClients = 'demo-folder-clients';
  static const demoInterviews = 'demo-folder-interviews';
  static const demoTeam = 'demo-folder-team';

  final Map<String, Folder> _folders = {};
  final Map<String, List<FolderShare>> _shares = {};
  int _seq = 0;

  InMemoryFoldersRepository({bool seed = true}) {
    if (!seed) return;
    for (final f in const [
      Folder(id: demoClients, name: 'Clients'),
      Folder(id: demoInterviews, name: 'Entretiens utilisateurs', parentId: demoClients),
      Folder(id: demoTeam, name: 'Équipe'),
    ]) {
      _folders[f.id] = f;
    }
  }

  /// Ajoute un dossier tel quel (ex. dossier partagé par un autre compte, en test).
  void seedFolder(Folder folder) => _folders[folder.id] = folder;

  Folder _get(String id) => _folders[id] ?? (throw const ApiException('not_found', status: 404));

  Folder _owned(String id) {
    final folder = _get(id);
    if (!folder.isOwner) throw const ApiException('forbidden', status: 403);
    return folder;
  }

  String _clean(String name) {
    final clean = cleanFolderName(name);
    if (clean.isEmpty) throw const ApiException('invalid_request', message: 'Nom vide', status: 400);
    return clean;
  }

  void _checkSibling(String? parentId, String name, {String? exceptId}) {
    final key = folderKey(name);
    if (_folders.values.any((f) => f.parentId == parentId && f.id != exceptId && folderKey(f.name) == key)) {
      throw const ApiException('folder_exists', status: 409);
    }
  }

  @override
  Future<List<Folder>> list() async =>
      _folders.values.map((f) => f.copyWith(sharedWith: _shares[f.id]?.length ?? 0)).toList();

  @override
  Future<Folder> create(String name, {String? parentId}) async {
    final clean = _clean(name);
    if (parentId != null) _owned(parentId);
    _checkSibling(parentId, clean);
    final folder = Folder(id: 'mem-folder-${++_seq}', name: clean, parentId: parentId);
    return _folders[folder.id] = folder;
  }

  @override
  Future<Folder> rename(String id, String name) async {
    final folder = _owned(id);
    final clean = _clean(name);
    _checkSibling(folder.parentId, clean, exceptId: id);
    return _folders[id] = folder.copyWith(name: clean);
  }

  @override
  Future<Folder> move(String id, String? parentId) async {
    final folder = _owned(id);
    if (parentId != null) {
      _owned(parentId);
      if (FolderTree(_folders.values).selfAndDescendants(id).contains(parentId)) {
        throw const ApiException('invalid_request', message: 'boucle', status: 400);
      }
    }
    _checkSibling(parentId, folder.name, exceptId: id);
    return _folders[id] = folder.copyWith(parentId: () => parentId);
  }

  @override
  Future<Folder> setArchived(String id, bool archived) async => _folders[id] = _owned(id).copyWith(archived: archived);

  @override
  Future<void> delete(String id) async {
    _owned(id);
    for (final f in FolderTree(_folders.values).selfAndDescendants(id)) {
      _folders.remove(f);
      _shares.remove(f);
    }
  }

  @override
  Future<List<FolderShare>> shares(String id) async {
    _owned(id);
    return List.of(_shares[id] ?? const []);
  }

  /// Démo : tout mobile FR valide est accepté (pas d'annuaire des comptes).
  @override
  Future<List<FolderShare>> share(String id, String phoneNumber) async {
    _owned(id);
    if (!RegExp(r'^\+33[67]\d{8}$').hasMatch(phoneNumber)) {
      throw const ApiException('invalid_phone_format', status: 400);
    }
    final list = _shares.putIfAbsent(id, () => []);
    if (!list.any((s) => s.phoneNumber == phoneNumber)) {
      list.add(FolderShare(userId: 'mem-user-$phoneNumber', name: phoneNumber, phoneNumber: phoneNumber));
    }
    return List.of(list);
  }

  @override
  Future<void> unshare(String id, String userId) async {
    // Invité : quitter retire le dossier (et ses sous-dossiers) de sa liste.
    if (!_get(id).isOwner) {
      FolderTree(_folders.values).selfAndDescendants(id).forEach(_folders.remove);
      return;
    }
    final list = _shares[id];
    if (list == null || !list.any((s) => s.userId == userId)) throw const ApiException('not_found', status: 404);
    list.removeWhere((s) => s.userId == userId);
  }
}
