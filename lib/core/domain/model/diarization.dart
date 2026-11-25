enum Severity { info, warning, blocking }

enum MappingSource { visual, review, none }

enum UtteranceSource { cluster, visualOverride, review, audioOnly }

/// Incohérence relevée entre la diarisation audio et les indices visuels.
class DiarizationIssue {
  final String code;
  final Severity severity;
  final String message;
  final String? speaker;
  final double? start;
  final List<String> names;

  const DiarizationIssue({
    required this.code,
    required this.severity,
    required this.message,
    this.speaker,
    this.start,
    this.names = const [],
  });
}

/// Intervenant audio (« A ») → nom vu à l'image.
class SpeakerMapping {
  final String speaker;
  final String? name;
  final double share;
  final int observations;
  final double speakingSeconds;
  final MappingSource source;
  final Map<String, double> votes;

  const SpeakerMapping({
    required this.speaker,
    required this.name,
    required this.share,
    required this.observations,
    required this.speakingSeconds,
    required this.source,
    required this.votes,
  });
}

class ReportUtterance {
  final int id;
  final double start;
  final double end;
  final String audioSpeaker;
  final String speaker;
  final UtteranceSource source;
  final String text;

  const ReportUtterance({
    required this.id,
    required this.start,
    required this.end,
    required this.audioSpeaker,
    required this.speaker,
    required this.source,
    required this.text,
  });
}

class DiarizationStats {
  final int utterances;
  final int clusters;
  final List<String> visualSpeakers;
  final int observations;
  final int usableObservations;
  final double coverage;
  final int overrides;

  const DiarizationStats({
    required this.utterances,
    required this.clusters,
    required this.visualSpeakers,
    required this.observations,
    required this.usableObservations,
    required this.coverage,
    required this.overrides,
  });
}

class DiarizationReport {
  final List<SpeakerMapping> mapping;
  final List<ReportUtterance> utterances;
  final List<DiarizationIssue> issues;
  final bool blocking;
  final DiarizationStats stats;

  const DiarizationReport({
    required this.mapping,
    required this.utterances,
    required this.issues,
    required this.blocking,
    required this.stats,
  });

  /// Noms candidats pour la validation : vus à l'image ou déjà associés.
  List<String> get knownNames {
    final names = <String>{
      ...stats.visualSpeakers,
      for (final m in mapping) ...m.votes.keys,
      for (final m in mapping)
        if (m.name != null) m.name!,
    };
    return names.toList()..sort();
  }
}

enum ReviewMode { meet, standard }

/// Décision de l'utilisateur sur une diarisation « à valider ».
class ReviewDecision {
  final ReviewMode mode;

  /// Intervenant audio → nom (null = « Intervenant X »).
  final Map<String, String?> mapping;
  final bool applyVisualOverrides;

  const ReviewDecision({this.mode = ReviewMode.meet, this.mapping = const {}, this.applyVisualOverrides = true});
}
