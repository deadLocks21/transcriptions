import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:macos_secure_bookmarks/macos_secure_bookmarks.dart';
import 'package:path/path.dart' as p;
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/watched_folder.dart';
import 'package:transcriptions/core/domain/services/recording_source.dart';
import 'package:transcriptions/infrastructure/files/xfile_media_file.dart';

/// Ordinateur : dossier lu avec dart:io. Sur macOS (bac à sable), l'accès au
/// dossier choisi est conservé entre deux lancements par un signet de sécurité.
class IoRecordingSource implements RecordingSource {
  final bool useBookmarks;
  final SecureBookmarks _bookmarks = SecureBookmarks();

  IoRecordingSource({required this.useBookmarks});

  @override
  bool get supported => true;

  static String _label(String path) {
    final home = Platform.environment['HOME'];
    return home != null && path.startsWith(home) ? '~${path.substring(home.length)}' : path;
  }

  @override
  Future<WatchedFolder?> pickFolder() async {
    final path = await FilePicker.platform.getDirectoryPath(dialogTitle: 'Dossier à suivre');
    if (path == null) return null;
    final ref = useBookmarks ? await _bookmarks.bookmark(Directory(path)) : path;
    return WatchedFolder(id: DateTime.now().microsecondsSinceEpoch.toString(), label: _label(path), ref: ref);
  }

  /// Exécute [body] avec l'accès au dossier (signet ouvert puis refermé sur macOS).
  Future<T> withFolder<T>(WatchedFolder folder, Future<T> Function(Directory dir) body) async {
    if (!useBookmarks) return body(Directory(folder.ref));
    final dir = await _bookmarks.resolveBookmark(folder.ref, isDirectory: true) as Directory;
    await _bookmarks.startAccessingSecurityScopedResource(dir);
    try {
      return await body(dir);
    } finally {
      await _bookmarks.stopAccessingSecurityScopedResource(dir);
    }
  }

  @override
  Future<List<DetectedRecording>> scan(WatchedFolder folder) => withFolder(folder, (dir) async {
    final out = <DetectedRecording>[];
    await for (final entity in dir.list(followLinks: false)) {
      final name = p.basename(entity.path);
      if (entity is! File || name.startsWith('.') || !isMediaFileName(name)) continue;
      final stat = await entity.stat();
      out.add(
        DetectedRecording(
          folderId: folder.id,
          name: name,
          size: stat.size,
          modified: stat.modified,
          location: entity.path,
        ),
      );
    }
    return out;
  });

  @override
  MediaFile open(WatchedFolder folder, DetectedRecording recording) => _IoFile(this, folder, recording);

  @override
  Future<void> forget(WatchedFolder folder) async {}
}

class _IoFile implements MediaFile {
  final IoRecordingSource _source;
  final WatchedFolder _folder;
  final DetectedRecording _recording;

  _IoFile(this._source, this._folder, this._recording);

  @override
  String get name => _recording.name;

  @override
  int get size => _recording.size;

  @override
  String get mimeType => mimeTypeFor(name);

  @override
  Stream<List<int>> openRead() => File(_recording.location).openRead();

  @override
  Future<T> withAccess<T>(Future<T> Function() body) => _source.withFolder(_folder, (_) => body());
}
