import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/application/services/folder_watch.service.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/watched_folder.dart';
import 'package:transcriptions/core/domain/services/recording_source.dart';
import 'package:transcriptions/infrastructure/watch/recording_source_factory.dart';
import 'package:transcriptions/infrastructure/watch/watched_folders_store.dart';

part 'watch_providers.g.dart';

@Riverpod(keepAlive: true)
RecordingSource recordingSource(Ref ref) => createRecordingSource();

@Riverpod(keepAlive: true)
WatchedFoldersRepository watchedFoldersRepository(Ref ref) => SharedPrefsWatchedFolders();

/// Horloge (remplacée dans les tests).
@Riverpod(keepAlive: true)
DateTime Function() clock(Ref ref) => DateTime.now;

/// Enregistrement proposé à l'import.
class PendingRecording {
  final WatchedFolder folder;
  final DetectedRecording recording;
  final MediaFile file;

  const PendingRecording(this.folder, this.recording, this.file);
}

class WatchState {
  final List<WatchedFolder> folders;
  final List<PendingRecording> pending;

  /// Dossier → message d'erreur du dernier passage (accès perdu, dossier supprimé…).
  final Map<String, String> errors;

  const WatchState({this.folders = const [], this.pending = const [], this.errors = const {}});
}

/// Suivi des dossiers : passage au démarrage, toutes les minutes et au retour
/// au premier plan ; les nouveaux fichiers sont proposés, jamais envoyés seuls.
@Riverpod(keepAlive: true)
class FolderWatch extends _$FolderWatch {
  static const interval = Duration(minutes: 1);

  bool _scanning = false;

  RecordingSource get _source => ref.read(recordingSourceProvider);
  WatchedFoldersRepository get _repo => ref.read(watchedFoldersRepositoryProvider);

  @override
  Future<WatchState> build() async {
    if (!_source.supported) return const WatchState();
    final timer = Timer.periodic(interval, (_) => scan());
    ref.onDispose(timer.cancel);
    final folders = await _repo.load();
    Future.microtask(scan);
    return WatchState(folders: folders);
  }

  WatchState get _current => state.value ?? const WatchState();

  Future<void> _saveFolders(List<WatchedFolder> folders) async {
    await _repo.save(folders);
    state = AsyncData(
      WatchState(
        folders: folders,
        pending: _current.pending.where((p) => folders.any((f) => f.id == p.folder.id)).toList(),
        errors: _current.errors,
      ),
    );
  }

  /// Ajoute un dossier ; les fichiers déjà présents ne seront pas proposés.
  /// false : sélection annulée.
  Future<bool> addFolder() async {
    final picked = await _source.pickFolder();
    if (picked == null) return false;
    final existing = await _source.scan(picked);
    await _saveFolders([..._current.folders, picked.withKnown(existing.map((r) => r.name))]);
    return true;
  }

  Future<void> removeFolder(String id) async {
    final folder = _current.folders.where((f) => f.id == id).firstOrNull;
    if (folder == null) return;
    await _source.forget(folder);
    await _saveFolders(_current.folders.where((f) => f.id != id).toList());
  }

  /// Ne plus proposer ces fichiers (importés ou ignorés).
  Future<void> markHandled(Iterable<PendingRecording> handled) async {
    final byFolder = <String, List<String>>{};
    for (final p in handled) {
      (byFolder[p.folder.id] ??= []).add(p.recording.name);
    }
    final handledSet = handled.toSet();
    final folders = [for (final f in _current.folders) byFolder[f.id] == null ? f : f.withKnown(byFolder[f.id]!)];
    await _repo.save(folders);
    state = AsyncData(
      WatchState(
        folders: folders,
        pending: _current.pending.where((p) => !handledSet.contains(p)).toList(),
        errors: _current.errors,
      ),
    );
  }

  /// Retrouve dans les dossiers suivis le fichier d'origine d'un appel (même nom,
  /// même taille) ; null s'il n'y est pas. Un dossier inaccessible est passé.
  Future<PendingRecording?> findRecording(String name, int size) async {
    if (!_source.supported) return null;
    final folders = (await future).folders;
    for (final folder in folders) {
      try {
        for (final r in await _source.scan(folder)) {
          if (r.name == name && r.size == size) return PendingRecording(folder, r, _source.open(folder, r));
        }
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  /// Un passage sur tous les dossiers.
  Future<void> scan() async {
    if (_scanning || !_source.supported || !ref.mounted) return;
    _scanning = true;
    try {
      final now = ref.read(clockProvider)();
      final pending = <PendingRecording>[];
      final errors = <String, String>{};
      // Les fichiers déjà proposés gardent le même objet (le bandeau ne clignote pas).
      final previous = {for (final p in _current.pending) '${p.folder.id}/${p.recording.name}': p};
      for (final folder in _current.folders) {
        try {
          for (final r in newRecordings(folder, await _source.scan(folder), now)) {
            pending.add(previous['${folder.id}/${r.name}'] ?? PendingRecording(folder, r, _source.open(folder, r)));
          }
        } catch (e) {
          errors[folder.id] = e.toString();
        }
      }
      if (!ref.mounted) return;
      // Importé ou ignoré pendant le passage : plus à proposer.
      final latest = {for (final f in _current.folders) f.id: f};
      final still = pending.where((p) => latest[p.folder.id]?.known.contains(p.recording.name) == false).toList();
      state = AsyncData(WatchState(folders: _current.folders, pending: still, errors: errors));
    } finally {
      _scanning = false;
    }
  }
}
