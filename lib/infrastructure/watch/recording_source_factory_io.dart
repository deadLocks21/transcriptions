import 'dart:io';

import 'package:transcriptions/core/domain/services/recording_source.dart';
import 'package:transcriptions/infrastructure/watch/io_recording_source.dart';
import 'package:transcriptions/infrastructure/watch/saf_recording_source.dart';
import 'package:transcriptions/infrastructure/watch/watched_folders_store.dart';

RecordingSource createRecordingSource() {
  if (Platform.isAndroid) return SafRecordingSource();
  if (Platform.isMacOS) return IoRecordingSource(useBookmarks: true);
  if (Platform.isLinux || Platform.isWindows) return IoRecordingSource(useBookmarks: false);
  return const UnsupportedRecordingSource(); // iOS : pas de dossier partagé à surveiller
}
