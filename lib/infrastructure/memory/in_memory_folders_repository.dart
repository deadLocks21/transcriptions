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

  Folder _get(String id) => _folders[id] ?? (throw const ApiException('not_found', status: 404));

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
  Future<List<Folder>> list() async => _folders.values.toList();

  @override
  Future<Folder> create(String name, {String? parentId}) async {
    final clean = _clean(name);
    if (parentId != null) _get(parentId);
    _checkSibling(parentId, clean);
    final folder = Folder(id: 'mem-folder-${++_seq}', name: clean, parentId: parentId);
    return _folders[folder.id] = folder;
  }

  @override
  Future<Folder> rename(String id, String name) async {
    final folder = _get(id);
    final clean = _clean(name);
    _checkSibling(folder.parentId, clean, exceptId: id);
    return _folders[id] = folder.copyWith(name: clean);
  }

  @override
  Future<Folder> move(String id, String? parentId) async {
    final folder = _get(id);
    if (parentId != null) {
      _get(parentId);
      if (FolderTree(_folders.values).selfAndDescendants(id).contains(parentId)) {
        throw const ApiException('invalid_request', message: 'boucle', status: 400);
      }
    }
    _checkSibling(parentId, folder.name, exceptId: id);
    return _folders[id] = folder.copyWith(parentId: () => parentId);
  }

  @override
  Future<Folder> setArchived(String id, bool archived) async => _folders[id] = _get(id).copyWith(archived: archived);

  @override
  Future<void> delete(String id) async {
    _get(id);
    for (final f in FolderTree(_folders.values).selfAndDescendants(id)) {
      _folders.remove(f);
    }
  }
}
