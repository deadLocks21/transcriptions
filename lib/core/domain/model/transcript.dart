/// Transcription d'un appel affichée et corrigée dans l'app (copie locale :
/// les corrections ne repartent pas vers Dovetail, elles réécrivent
/// `transcription.md` sur kDrive).
library;

/// `waiting` : Dovetail transcrit encore (vérification automatique) ;
/// `unavailable` : rien trouvé après plusieurs jours.
enum TranscriptStatus { none, waiting, ready, unavailable }

enum KdriveSync { pending, written, failed }

enum TranscriptSource { dovetail, diarization }

/// Résumé publié avec chaque appel (liste et détail).
class TranscriptSummary {
  final TranscriptStatus status;
  final int lines;
  final DateTime? editedAt;
  final KdriveSync? kdrive;

  const TranscriptSummary({required this.status, this.lines = 0, this.editedAt, this.kdrive});

  static const none = TranscriptSummary(status: TranscriptStatus.none);
}

class TranscriptLine {
  final int id;

  /// Libellé de voix (« Participant 1 ») ou nom choisi lors d'une réattribution.
  final String speaker;
  final double start;
  final String text;
  final bool edited;

  const TranscriptLine({
    required this.id,
    required this.speaker,
    required this.start,
    required this.text,
    this.edited = false,
  });
}

class CallTranscript {
  final TranscriptSource source;
  final DateTime? editedAt;

  /// Voix dans l'ordre d'apparition.
  final List<String> speakers;

  /// Libellé de voix → nom affiché.
  final Map<String, String> speakerNames;
  final List<TranscriptLine> lines;
  final KdriveSync kdrive;
  final String? kdriveError;

  const CallTranscript({
    required this.source,
    required this.editedAt,
    required this.speakers,
    required this.speakerNames,
    required this.lines,
    required this.kdrive,
    this.kdriveError,
  });

  String displayName(String speaker) => speakerNames[speaker] ?? speaker;
}

/// Correction envoyée au serveur : seules les répliques touchées.
class LineEdit {
  final int id;
  final String? text;
  final String? speaker;
  final bool deleted;

  const LineEdit(this.id, {this.text, this.speaker, this.deleted = false});
}

class TranscriptEdit {
  /// Libellé → nom ; null efface le nom (retour au libellé).
  final Map<String, String?> speakerNames;
  final List<LineEdit> lines;

  const TranscriptEdit({this.speakerNames = const {}, this.lines = const []});
}
