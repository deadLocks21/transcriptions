import 'package:transcriptions/core/domain/model/diarization.dart';
import 'package:transcriptions/core/domain/model/transcript.dart';

enum CallStatus { awaitingUpload, queued, processing, needsReview, done, failed }

enum SourceHint { auto, meet, other }

/// `import` : donnée déjà transcrite dans Dovetail, récupérée par lien et archivée sur kDrive.
enum Pipeline { standard, meet, import }

enum MediaKind { audio, video }

/// Étapes du pipeline serveur, dans l'ordre d'exécution.
enum CallStep { download, probe, kdrive, transcribe, visual, fusion, dovetail, sidecars }

enum StepStatus { pending, running, done, skipped, failed }

class StepState {
  final StepStatus status;
  final String? note;
  final String? error;
  final int? progress;
  final int? total;

  const StepState({required this.status, this.note, this.error, this.progress, this.total});

  /// Avancement 0–1 si l'étape le publie (images analysées, blocs envoyés).
  double? get fraction =>
      (progress != null && total != null && total! > 0) ? (progress! / total!).clamp(0, 1).toDouble() : null;
}

/// Un appel (enregistrement audio ou vidéo) et l'état de son traitement.
class Call {
  final String id;
  final String title;
  final String originalFilename;
  final String contentType;
  final int sizeBytes;
  final MediaKind mediaKind;
  final SourceHint sourceHint;
  final List<String> participants;

  /// Dossiers de rangement (locaux, sans équivalent kDrive) ; un appel peut être dans plusieurs.
  final List<String> folderIds;

  /// Le compte connecté a envoyé l'appel. Sinon il le voit via un dossier
  /// partagé avec lui : lecture seule (ni renommage, ni rangement, ni correction).
  final bool isOwner;
  final DateTime? recordedAt;
  final CallStatus status;
  final CallStep? currentStep;
  final Pipeline? pipeline;
  final Map<CallStep, StepState> steps;
  final String? error;
  final double? durationSeconds;
  final String? kdriveFolderPath;
  final String? kdriveUrl;
  final String? dovetailProjectId;
  final String? dovetailUrl;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Présent sur le détail d'un appel diarisé (vidéo Meet).
  final DiarizationReport? diarization;

  /// Transcription consultable et corrigeable dans l'app.
  final TranscriptSummary transcript;

  const Call({
    required this.id,
    required this.title,
    required this.originalFilename,
    required this.contentType,
    required this.sizeBytes,
    required this.mediaKind,
    required this.sourceHint,
    required this.participants,
    this.folderIds = const [],
    this.isOwner = true,
    required this.recordedAt,
    required this.status,
    required this.currentStep,
    required this.pipeline,
    required this.steps,
    required this.error,
    required this.durationSeconds,
    required this.kdriveFolderPath,
    required this.kdriveUrl,
    required this.dovetailProjectId,
    required this.dovetailUrl,
    required this.createdAt,
    required this.updatedAt,
    this.diarization,
    this.transcript = TranscriptSummary.none,
  });

  /// Le serveur travaille encore dessus : à rafraîchir régulièrement.
  bool get isActive =>
      status == CallStatus.queued || status == CallStatus.processing || status == CallStatus.awaitingUpload;

  /// Date affichée et ordre de la liste : enregistrement, sinon création.
  DateTime get date => recordedAt ?? createdAt;

  StepState stepState(CallStep step) => steps[step] ?? const StepState(status: StepStatus.pending);

  /// Renommable hors traitement : en file ou en cours, le serveur lit le titre
  /// pour nommer le dossier kDrive et la donnée Dovetail.
  bool get canRename => isOwner && status != CallStatus.queued && status != CallStatus.processing;

  Call copyWith({
    String? title,
    List<String>? participants,
    List<String>? folderIds,
    CallStatus? status,
    DiarizationReport? diarization,
    TranscriptSummary? transcript,
    DateTime? updatedAt,
  }) =>
      Call(
        id: id,
        title: title ?? this.title,
        originalFilename: originalFilename,
        contentType: contentType,
        sizeBytes: sizeBytes,
        mediaKind: mediaKind,
        sourceHint: sourceHint,
        participants: participants ?? this.participants,
        folderIds: folderIds ?? this.folderIds,
        isOwner: isOwner,
        recordedAt: recordedAt,
        status: status ?? this.status,
        currentStep: currentStep,
        pipeline: pipeline,
        steps: steps,
        error: error,
        durationSeconds: durationSeconds,
        kdriveFolderPath: kdriveFolderPath,
        kdriveUrl: kdriveUrl,
        dovetailProjectId: dovetailProjectId,
        dovetailUrl: dovetailUrl,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        diarization: diarization ?? this.diarization,
        transcript: transcript ?? this.transcript,
      );

  @override
  bool operator ==(Object other) => other is Call && other.id == id && other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, updatedAt);
}

/// Du plus récent au plus ancien d'après [Call.date] ; à date égale, le dernier créé d'abord.
int compareByDateDesc(Call a, Call b) {
  final byDate = b.date.compareTo(a.date);
  return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
}
