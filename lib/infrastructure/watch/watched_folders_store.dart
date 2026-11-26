import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/watched_folder.dart';
import 'package:transcriptions/core/domain/services/recording_source.dart';

/// Dossiers surveillés dans les préférences de l'app (propres à l'appareil).
class SharedPrefsWatchedFolders implements WatchedFoldersRepository {
  static const _key = 'transcriptions.watched_folders';

  @override
  Future<List<WatchedFolder>> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return const [];
    return (jsonDecode(raw) as List).map((e) => WatchedFolder.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  @override
  Future<void> save(List<WatchedFolder> folders) async =>
      (await SharedPreferences.getInstance()).setString(_key, jsonEncode([for (final f in folders) f.toJson()]));
}

class InMemoryWatchedFolders implements WatchedFoldersRepository {
  List<WatchedFolder> folders;

  InMemoryWatchedFolders([this.folders = const []]);

  @override
  Future<List<WatchedFolder>> load() async => folders;

  @override
  Future<void> save(List<WatchedFolder> folders) async => this.folders = folders;
}

/// Web : pas d'accès aux dossiers de l'appareil.
class UnsupportedRecordingSource implements RecordingSource {
  const UnsupportedRecordingSource();

  @override
  bool get supported => false;

  @override
  Future<WatchedFolder?> pickFolder() async => null;

  @override
  Future<List<DetectedRecording>> scan(WatchedFolder folder) async => const [];

  @override
  MediaFile open(WatchedFolder folder, DetectedRecording recording) => throw UnsupportedError('suivi de dossiers');

  @override
  Future<void> forget(WatchedFolder folder) async {}
}
