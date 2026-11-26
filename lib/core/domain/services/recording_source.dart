import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/watched_folder.dart';

/// Accès aux dossiers de l'appareil (sélection persistante, listage, lecture).
abstract interface class RecordingSource {
  /// false : plateforme sans suivi de dossiers (web).
  bool get supported;

  /// Sélecteur de dossier natif ; null si annulé.
  Future<WatchedFolder?> pickFolder();

  /// Fichiers audio/vidéo du dossier (premier niveau). Lève si l'accès est perdu.
  Future<List<DetectedRecording>> scan(WatchedFolder folder);

  /// Le fichier, prêt à être envoyé en flux.
  MediaFile open(WatchedFolder folder, DetectedRecording recording);

  /// Rend l'accès persistant (dossier retiré du suivi).
  Future<void> forget(WatchedFolder folder);
}

/// Dossiers surveillés, conservés sur l'appareil.
abstract interface class WatchedFoldersRepository {
  Future<List<WatchedFolder>> load();
  Future<void> save(List<WatchedFolder> folders);
}
