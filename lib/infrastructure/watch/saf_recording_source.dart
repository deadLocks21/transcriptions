import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/watched_folder.dart';
import 'package:transcriptions/core/domain/services/recording_source.dart';
import 'package:transcriptions/infrastructure/files/xfile_media_file.dart';

/// Android : dossier choisi via le Storage Access Framework, avec une
/// permission de lecture persistante (aucune permission de stockage globale).
class SafRecordingSource implements RecordingSource {
  final _util = SafUtil();
  final _stream = SafStream();

  @override
  bool get supported => true;

  @override
  Future<WatchedFolder?> pickFolder() async {
    final dir = await _util.pickDirectory(persistablePermission: true, writePermission: false);
    if (dir == null) return null;
    return WatchedFolder(id: DateTime.now().microsecondsSinceEpoch.toString(), label: dir.name, ref: dir.uri);
  }

  @override
  Future<List<DetectedRecording>> scan(WatchedFolder folder) async {
    if (!await _util.hasPersistedPermission(folder.ref)) {
      throw StateError('accès au dossier perdu');
    }
    final files = await _util.list(folder.ref);
    return [
      for (final f in files)
        if (!f.isDir && !f.name.startsWith('.') && isMediaFileName(f.name))
          DetectedRecording(
            folderId: folder.id,
            name: f.name,
            size: f.length,
            modified: DateTime.fromMillisecondsSinceEpoch(f.lastModified),
            location: f.uri,
          ),
    ];
  }

  @override
  MediaFile open(WatchedFolder folder, DetectedRecording recording) => _SafFile(_stream, recording);

  @override
  Future<void> forget(WatchedFolder folder) => _util.releasePersistedPermission(folder.ref);
}

class _SafFile implements MediaFile {
  final SafStream _stream;
  final DetectedRecording _recording;

  _SafFile(this._stream, this._recording);

  @override
  String get name => _recording.name;

  @override
  int get size => _recording.size;

  @override
  String get mimeType => mimeTypeFor(name);

  @override
  Stream<List<int>> openRead() =>
      Stream.fromFuture(_stream.readFileStream(_recording.location, bufferSize: 1 << 20)).asyncExpand((s) => s);

  @override
  Future<T> withAccess<T>(Future<T> Function() body) => body();
}
