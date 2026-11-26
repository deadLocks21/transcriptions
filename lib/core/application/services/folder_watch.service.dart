import 'package:transcriptions/core/domain/model/watched_folder.dart';

/// Délai sans modification avant de proposer un fichier : un enregistrement en
/// cours d'écriture (capture d'écran, OBS) n'est proposé qu'une fois terminé.
const settleDelay = Duration(seconds: 30);

/// Fichiers à proposer : inconnus du dossier et stables depuis [settleDelay].
List<DetectedRecording> newRecordings(WatchedFolder folder, List<DetectedRecording> found, DateTime now) =>
    found
        .where((r) => !folder.known.contains(r.name) && now.difference(r.modified) >= settleDelay && r.size > 0)
        .toList()
      ..sort((a, b) => b.modified.compareTo(a.modified));
