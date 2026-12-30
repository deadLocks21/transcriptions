import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/diarization.dart';
import 'package:transcriptions/core/domain/model/folder.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/model/transcript.dart';

/// Conversion JSON (snake_case de l'API) ↔ modèles du domaine, écrite à la main.

T _enumByName<T extends Enum>(List<T> values, String? raw, T fallback) {
  if (raw == null) return fallback;
  final camel = raw.replaceAllMapped(RegExp(r'_([a-z])'), (m) => m.group(1)!.toUpperCase());
  return values.firstWhere((v) => v.name == camel, orElse: () => fallback);
}

T? _enumOrNull<T extends Enum>(List<T> values, String? raw) {
  if (raw == null) return null;
  final camel = raw.replaceAllMapped(RegExp(r'_([a-z])'), (m) => m.group(1)!.toUpperCase());
  for (final v in values) {
    if (v.name == camel) return v;
  }
  return null;
}

DateTime? _date(Object? raw) => raw is String ? DateTime.tryParse(raw)?.toLocal() : null;
double? _double(Object? raw) => raw is num ? raw.toDouble() : null;
Map<String, dynamic> _map(Object? raw) => raw is Map ? raw.cast<String, dynamic>() : const {};
List<dynamic> _list(Object? raw) => raw is List ? raw : const [];

StepState stepFromJson(Map<String, dynamic> j) => StepState(
      status: _enumByName(StepStatus.values, j['status'] as String?, StepStatus.pending),
      note: j['note'] as String?,
      error: j['error'] as String?,
      progress: (j['progress'] as num?)?.toInt(),
      total: (j['total'] as num?)?.toInt(),
    );

Call callFromJson(Map<String, dynamic> j) {
  final steps = <CallStep, StepState>{};
  _map(j['steps']).forEach((key, value) {
    final step = _enumOrNull(CallStep.values, key);
    if (step != null && value is Map) steps[step] = stepFromJson(value.cast<String, dynamic>());
  });
  final kdrive = _map(j['kdrive']);
  final dovetail = _map(j['dovetail']);
  return Call(
    id: j['id'] as String,
    title: j['title'] as String? ?? '',
    originalFilename: j['original_filename'] as String? ?? '',
    contentType: j['content_type'] as String? ?? '',
    sizeBytes: (j['size_bytes'] as num?)?.toInt() ?? 0,
    mediaKind: _enumByName(MediaKind.values, j['media_kind'] as String?, MediaKind.audio),
    sourceHint: _enumByName(SourceHint.values, j['source_hint'] as String?, SourceHint.auto),
    participants: _list(j['participants']).whereType<String>().toList(),
    folderIds: _list(j['folder_ids']).whereType<String>().toList(),
    isOwner: (j['role'] as String? ?? 'owner') == 'owner',
    recordedAt: _date(j['recorded_at']),
    status: _enumByName(CallStatus.values, j['status'] as String?, CallStatus.queued),
    currentStep: _enumOrNull(CallStep.values, j['current_step'] as String?),
    pipeline: _enumOrNull(Pipeline.values, j['pipeline'] as String?),
    steps: steps,
    error: j['error'] as String?,
    durationSeconds: _double(j['duration_seconds']),
    kdriveFolderPath: kdrive['folder_path'] as String?,
    kdriveUrl: kdrive['url'] as String?,
    dovetailProjectId: dovetail['project_id'] as String?,
    dovetailUrl: dovetail['url'] as String?,
    createdAt: _date(j['created_at']) ?? DateTime.now(),
    updatedAt: _date(j['updated_at']) ?? DateTime.now(),
    diarization: j['diarization'] is Map ? diarizationFromJson(_map(j['diarization'])) : null,
    transcript: transcriptSummaryFromJson(_map(j['transcript'])),
  );
}

TranscriptSummary transcriptSummaryFromJson(Map<String, dynamic> j) => TranscriptSummary(
      status: _enumByName(TranscriptStatus.values, j['status'] as String?, TranscriptStatus.none),
      lines: (j['lines'] as num?)?.toInt() ?? 0,
      editedAt: _date(j['edited_at']),
      kdrive: _enumOrNull(KdriveSync.values, j['kdrive'] as String?),
    );

CallTranscript transcriptFromJson(Map<String, dynamic> j) {
  final kdrive = _map(j['kdrive']);
  return CallTranscript(
    source: _enumByName(TranscriptSource.values, j['source'] as String?, TranscriptSource.dovetail),
    editedAt: _date(j['edited_at']),
    speakers: _list(j['speakers']).map((s) => _map(s)['label']).whereType<String>().toList(),
    speakerNames: _map(j['speaker_names']).map((k, v) => MapEntry(k, v.toString())),
    lines: _list(j['lines']).map((raw) {
      final l = _map(raw);
      return TranscriptLine(
        id: (l['id'] as num?)?.toInt() ?? 0,
        speaker: l['speaker'] as String? ?? '?',
        start: _double(l['start']) ?? 0,
        text: l['text'] as String? ?? '',
        edited: l['edited'] == true,
      );
    }).toList(),
    kdrive: _enumByName(KdriveSync.values, kdrive['status'] as String?, KdriveSync.pending),
    kdriveError: kdrive['error'] as String?,
  );
}

Map<String, dynamic> transcriptEditToJson(TranscriptEdit e) => {
      if (e.speakerNames.isNotEmpty) 'speaker_names': e.speakerNames,
      if (e.lines.isNotEmpty)
        'lines': [
          for (final l in e.lines)
            {
              'id': l.id,
              if (l.deleted) 'deleted': true,
              if (!l.deleted && l.text != null) 'text': l.text,
              if (!l.deleted && l.speaker != null) 'speaker': l.speaker,
            },
        ],
    };

DiarizationReport diarizationFromJson(Map<String, dynamic> j) {
  final stats = _map(j['stats']);
  return DiarizationReport(
    blocking: j['blocking'] == true,
    mapping: _list(j['mapping']).map((raw) {
      final m = _map(raw);
      return SpeakerMapping(
        speaker: m['speaker'] as String? ?? '?',
        name: m['name'] as String?,
        share: _double(m['share']) ?? 0,
        observations: (m['observations'] as num?)?.toInt() ?? 0,
        speakingSeconds: _double(m['speaking_seconds']) ?? 0,
        source: _enumByName(MappingSource.values, m['source'] as String?, MappingSource.none),
        votes: _map(m['votes']).map((k, v) => MapEntry(k, _double(v) ?? 0)),
      );
    }).toList(),
    utterances: _list(j['utterances']).map((raw) {
      final u = _map(raw);
      return ReportUtterance(
        id: (u['id'] as num?)?.toInt() ?? 0,
        start: _double(u['start']) ?? 0,
        end: _double(u['end']) ?? 0,
        audioSpeaker: u['audio_speaker'] as String? ?? '?',
        speaker: u['speaker'] as String? ?? '?',
        source: _enumByName(UtteranceSource.values, u['source'] as String?, UtteranceSource.cluster),
        text: u['text'] as String? ?? '',
      );
    }).toList(),
    issues: _list(j['issues']).map((raw) {
      final i = _map(raw);
      return DiarizationIssue(
        code: i['code'] as String? ?? '',
        severity: _enumByName(Severity.values, i['severity'] as String?, Severity.info),
        message: i['message'] as String? ?? '',
        speaker: i['speaker'] as String?,
        start: _double(i['start']),
        names: _list(i['names']).whereType<String>().toList(),
      );
    }).toList(),
    stats: DiarizationStats(
      utterances: (stats['utterances'] as num?)?.toInt() ?? 0,
      clusters: (stats['clusters'] as num?)?.toInt() ?? 0,
      visualSpeakers: _list(stats['visual_speakers']).whereType<String>().toList(),
      observations: (stats['observations'] as num?)?.toInt() ?? 0,
      usableObservations: (stats['usable_observations'] as num?)?.toInt() ?? 0,
      coverage: _double(stats['coverage']) ?? 0,
      overrides: (stats['overrides'] as num?)?.toInt() ?? 0,
    ),
  );
}

Map<String, dynamic> reviewToJson(ReviewDecision d) => {
      'mode': d.mode.name,
      'mapping': d.mapping,
      'apply_visual_overrides': d.applyVisualOverrides,
    };

ServerInfo serverInfoFromJson(Map<String, dynamic> j) => ServerInfo(
      fakeIntegrations: j['fake_integrations'] == true,
      meetDiarization: j['meet_diarization'] == true,
      defaultProjectId: j['dovetail_default_project_id'] as String?,
      maxUploadBytes: (j['max_upload_bytes'] as num?)?.toInt() ?? 0,
      visionModel: j['vision_model'] as String? ?? '',
      assistant: j['assistant'] == true,
      titles: j['titles'] == true,
    );

ServerModels serverModelsFromJson(Map<String, dynamic> j) {
  final values = _map(j['models']);
  final defaults = _map(j['defaults']);
  return ServerModels(
    byKind: {
      for (final kind in ModelKind.values)
        kind: ServerModel(
          value: values[kind.name] as String? ?? defaults[kind.name] as String? ?? '',
          fallback: defaults[kind.name] as String? ?? values[kind.name] as String? ?? '',
        ),
    },
    available: [
      for (final m in (j['available'] as List? ?? const []).whereType<Map<String, dynamic>>())
        if ((m['id'] as String? ?? '').isNotEmpty)
          ModelChoice(id: m['id'] as String, name: m['name'] as String? ?? m['id'] as String),
    ],
    updatedAt: _date(j['updated_at']),
    updatedBy: j['updated_by'] as String?,
  );
}

Folder folderFromJson(Map<String, dynamic> j) =>
    Folder(
  id: j['id'] as String,
  name: j['name'] as String? ?? '',
  parentId: j['parent_id'] as String?,
  archived: j['archived_at'] != null,
  // Serveur d'avant le partage : tout est au compte connecté.
  isOwner: (j['role'] as String? ?? 'owner') == 'owner',
  ownerName: switch (j['owner']) {
    final Map<dynamic, dynamic> o => '${o['first_name'] ?? ''} ${o['last_name'] ?? ''}'.trim(),
    _ => null,
  },
  sharedWith: (j['shared_with'] as num?)?.toInt() ?? 0,
);

FolderShare folderShareFromJson(Map<String, dynamic> j) => FolderShare(
  userId: j['user_id'] as String,
  name: '${j['first_name'] ?? ''} ${j['last_name'] ?? ''}'.trim(),
  phoneNumber: j['phone_number'] as String? ?? '',
);
