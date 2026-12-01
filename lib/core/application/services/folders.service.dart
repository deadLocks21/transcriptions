import 'package:transcriptions/core/application/services/participants.service.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/folder.dart';

/// Nom affiché : espaces compactés (même règle que le serveur).
String cleanFolderName(String raw) => raw.replaceAll(RegExp(r'\s+'), ' ').trim();

/// Clé d'unicité entre frères : sans casse ni accents.
String folderKey(String name) => searchKey(cleanFolderName(name));

/// Arborescence reconstruite depuis la liste à plat renvoyée par l'API.
/// Un dossier dont le parent est inconnu est traité comme une racine.
class FolderTree {
  final Map<String, Folder> byId;
  final Map<String?, List<Folder>> _children = {};

  FolderTree(Iterable<Folder> folders) : byId = {for (final f in folders) f.id: f} {
    for (final f in byId.values) {
      final parent = byId.containsKey(f.parentId) ? f.parentId : null;
      _children.putIfAbsent(parent, () => []).add(f);
    }
    for (final list in _children.values) {
      list.sort((a, b) => searchKey(a.name).compareTo(searchKey(b.name)));
    }
  }

  bool get isEmpty => byId.isEmpty;

  List<Folder> get roots => children(null);

  List<Folder> children(String? id) => _children[id] ?? const [];

  /// [id] et tous ses descendants.
  Set<String> selfAndDescendants(String id) {
    final out = <String>{};
    void walk(String cur) {
      if (!out.add(cur)) return;
      for (final c in children(cur)) {
        walk(c.id);
      }
    }

    walk(id);
    return out;
  }

  /// Chemin depuis la racine jusqu'à [id] inclus.
  List<Folder> path(String id) {
    final out = <Folder>[];
    final seen = <String>{};
    for (Folder? cur = byId[id]; cur != null && seen.add(cur.id); cur = byId[cur.parentId]) {
      out.insert(0, cur);
    }
    return out;
  }

  /// « Clients / Acme / Kick-off ».
  String pathLabel(String id) => path(id).map((f) => f.name).join(' / ');

  /// Parcours en profondeur (ordre d'affichage) avec la profondeur de chaque dossier ;
  /// [excludeSubtreeOf] retire un dossier et ses descendants (cibles de déplacement).
  List<(Folder, int)> flatten({String? excludeSubtreeOf}) {
    final out = <(Folder, int)>[];
    void walk(String? parent, int depth) {
      for (final f in children(parent)) {
        if (f.id == excludeSubtreeOf) continue;
        out.add((f, depth));
        walk(f.id, depth + 1);
      }
    }

    walk(null, 0);
    return out;
  }

  /// Dossiers connus parmi [ids] (ceux supprimés entre-temps sont ignorés), par chemin.
  List<Folder> resolve(Iterable<String> ids) {
    final list = ids.toSet().map((id) => byId[id]).whereType<Folder>().toList();
    list.sort((a, b) => searchKey(pathLabel(a.id)).compareTo(searchKey(pathLabel(b.id))));
    return list;
  }

  /// Archivé lui-même ou sous un dossier archivé.
  bool isArchived(String id) => path(id).any((f) => f.archived);

  /// Appel masqué de l'accueil : rangé, et uniquement dans des dossiers archivés.
  bool isCallArchived(Call call) {
    final folders = resolve(call.folderIds);
    return folders.isNotEmpty && folders.every((f) => isArchived(f.id));
  }

  /// L'appel est rangé dans [folderId] ou l'un de ses sous-dossiers.
  bool contains(String folderId, Call call) {
    final ids = selfAndDescendants(folderId);
    return call.folderIds.any(ids.contains);
  }

  /// Nombre d'appels rangés dans [folderId] ou ses sous-dossiers (chacun compté une fois).
  int callCount(String folderId, Iterable<Call> calls) => calls.where((c) => contains(folderId, c)).length;

  /// Dossiers de [ids] en un libellé compact : la partie commune d'un même dossier
  /// racine n'est écrite qu'une fois. « Clients : Acme / Kick-off, Beta · Équipe ».
  /// Chaque dossier garde au moins son propre nom après le « : ».
  String summaryLabel(Iterable<String> ids) {
    final groups = <String, List<List<Folder>>>{};
    for (final f in resolve(ids)) {
      final p = path(f.id);
      (groups[p.first.id] ??= []).add(p);
    }
    String names(Iterable<Folder> folders) => folders.map((f) => f.name).join(' / ');
    return groups.values.map((paths) {
      if (paths.length == 1) return names(paths.single);
      final shortest = paths.map((p) => p.length).reduce((a, b) => a < b ? a : b);
      var common = 0;
      while (common < shortest - 1 && paths.every((p) => p[common].id == paths.first[common].id)) {
        common++;
      }
      if (common == 0) return paths.map(names).join(' · ');
      return '${names(paths.first.take(common))} : ${paths.map((p) => names(p.skip(common))).join(', ')}';
    }).join(' · ');
  }

  /// Noms des dossiers de l'appel (pour la recherche libre).
  List<String> namesOf(Call call) => resolve(call.folderIds).map((f) => f.name).toList();
}
