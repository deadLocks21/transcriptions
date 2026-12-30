import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/diarization.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/model/transcript.dart';
import 'package:transcriptions/core/domain/model/upload.dart';

/// Port d'accès aux appels côté serveur.
abstract interface class CallsRepository {
  Future<List<Call>> list();
  Future<Call> get(String id);

  /// Déclare l'appel (métadonnées) ; le fichier suit via [uploadFile].
  Future<Call> create(UploadRequest request);
  Future<Call> uploadFile(String callId, MediaFile file, {void Function(int sent, int total)? onProgress});

  Future<Call> retry(String id);

  /// Renomme l'appel : titre, dossier et fichier kDrive, donnée Dovetail.
  Future<Call> rename(String id, String title);

  /// Deux ou trois titres proposés par Claude d'après la transcription (rien n'est
  /// enregistré). `no_transcript` tant qu'elle n'est pas là, `titles_disabled` sans
  /// clé Claude, `rate_limited` au-delà du quota quotidien.
  Future<List<String>> suggestTitles(String id);

  /// Donnée déjà transcrite dans Dovetail (lien `…/data/<id>`) : le serveur récupère
  /// le média et l'archive sur kDrive avec la transcription.
  Future<Call> importFromDovetail(String url, {List<String> participants = const []});

  /// Participants saisis après coup (local, pour la recherche ; modifiables à tout moment).
  Future<Call> updateParticipants(String id, List<String> participants);

  /// Remplace les dossiers de rangement de l'appel (à tout moment, même en traitement).
  Future<Call> updateFolders(String id, List<String> folderIds);
  /// Transcription de l'appel (`no_transcript` tant qu'elle n'est pas récupérée).
  Future<CallTranscript> getTranscript(String id);

  /// Corrige des répliques et/ou nomme les voix ; renvoie la transcription à jour.
  Future<CallTranscript> updateTranscript(String id, TranscriptEdit edit);

  /// Sous-titres WebVTT de la transcription (corrections et noms des voix compris).
  Future<String> transcriptVtt(String id);

  /// Vérifie tout de suite dans Dovetail ; [overwrite] remplace une transcription corrigée.
  Future<Call> refreshTranscript(String id, {bool overwrite = false});

  Future<DiarizationReport> previewReview(String id, ReviewDecision decision);
  Future<Call> submitReview(String id, ReviewDecision decision);
  Future<void> delete(String id);

  Future<List<DovetailProject>> dovetailProjects();
  Future<ServerInfo> serverInfo();

  /// Modèles Claude du serveur, partagés par tous les comptes.
  Future<ServerModels> serverModels();

  /// Change les modèles donnés ; `null` ou vide revient à la valeur du `.env`
  /// du serveur. Les usages absents de [changes] ne bougent pas.
  Future<ServerModels> updateServerModels(Map<ModelKind, String?> changes);
}

/// Erreur renvoyée par l'API (`{ error: { code, message } }`) ou réseau.
class ApiException implements Exception {
  final String code;
  final String? message;
  final int? status;

  const ApiException(this.code, {this.message, this.status});

  @override
  String toString() => message == null ? code : '$code — $message';
}
