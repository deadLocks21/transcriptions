import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';

const _mimeByExtension = {
  'mp3': 'audio/mpeg',
  'm4a': 'audio/mp4',
  'wav': 'audio/wav',
  'aac': 'audio/aac',
  'ogg': 'audio/ogg',
  'oga': 'audio/ogg',
  'opus': 'audio/opus',
  'flac': 'audio/flac',
  'mp4': 'video/mp4',
  'm4v': 'video/mp4',
  'mov': 'video/quicktime',
  'webm': 'video/webm',
  'mkv': 'video/x-matroska',
  'mpeg': 'video/mpeg',
  'mpg': 'video/mpeg',
  'avi': 'video/x-msvideo',
};

/// Extensions acceptées (sélecteur de fichiers + glisser-déposer).
final mediaExtensions = _mimeByExtension.keys.toList(growable: false);

String mimeTypeFor(String name, {String? fallback}) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  return _mimeByExtension[ext] ?? (fallback?.isNotEmpty == true ? fallback! : 'application/octet-stream');
}

bool isMediaFileName(String name) => _mimeByExtension.containsKey(name.split('.').last.toLowerCase());

/// [MediaFile] adossé à un [XFile] (chemin sur desktop/mobile, octets sur web).
class XFileMediaFile implements MediaFile {
  final XFile _file;
  @override
  final int size;
  final Uint8List? _appleBookmark;

  XFileMediaFile._(this._file, this.size, this._appleBookmark);

  static Future<XFileMediaFile> from(XFile file) async {
    final bookmark = file is DropItem ? file.extraAppleBookmark : null;
    return XFileMediaFile._(file, await file.length(), bookmark);
  }

  @override
  String get name => _file.name;

  @override
  String get mimeType => mimeTypeFor(_file.name, fallback: _file.mimeType);

  @override
  Stream<List<int>> openRead() => _file.openRead();

  /// Fichier déposé hors du bac à sable macOS : accès temporaire via le
  /// signet de sécurité fourni par `desktop_drop`.
  @override
  Future<T> withAccess<T>(Future<T> Function() body) async {
    final bookmark = _appleBookmark;
    if (bookmark == null || bookmark.isEmpty) return body();
    await DesktopDrop.instance.startAccessingSecurityScopedResource(bookmark: bookmark);
    try {
      return await body();
    } finally {
      await DesktopDrop.instance.stopAccessingSecurityScopedResource(bookmark: bookmark);
    }
  }
}
