import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/watched_folder.dart';
import 'package:transcriptions/core/domain/services/recording_source.dart';

/// Dossier simulé : fichiers ajoutés à la main, sélection préparée à l'avance.
class FakeRecordingSource implements RecordingSource {
  final Map<String, List<DetectedRecording>> files = {};
  final Set<String> broken = {};
  final List<String> forgotten = [];
  WatchedFolder? nextPick;

  void put(String folderId, String name, DateTime modified, {int size = 1000}) {
    (files[folderId] ??= []).removeWhere((r) => r.name == name);
    files[folderId]!.add(
      DetectedRecording(folderId: folderId, name: name, size: size, modified: modified, location: '/$folderId/$name'),
    );
  }

  @override
  bool get supported => true;

  @override
  Future<WatchedFolder?> pickFolder() async => nextPick;

  @override
  Future<List<DetectedRecording>> scan(WatchedFolder folder) async {
    if (broken.contains(folder.id)) throw StateError('accès au dossier perdu');
    return [...?files[folder.id]];
  }

  @override
  MediaFile open(WatchedFolder folder, DetectedRecording recording) => FakeMediaFile(recording.name, recording.size);

  @override
  Future<void> forget(WatchedFolder folder) async => forgotten.add(folder.id);
}

class FakeMediaFile implements MediaFile {
  @override
  final String name;
  @override
  final int size;

  FakeMediaFile(this.name, this.size);

  @override
  String get mimeType => name.endsWith('.m4a') ? 'audio/mp4' : 'video/quicktime';

  @override
  Stream<List<int>> openRead() => Stream.value(List.filled(size, 0));

  @override
  Future<T> withAccess<T>(Future<T> Function() body) => body();
}
