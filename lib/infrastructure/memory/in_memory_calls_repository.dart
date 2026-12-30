import 'dart:async';

import 'package:transcriptions/core/application/services/participants.service.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/diarization.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/model/transcript.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_folders_repository.dart';

/// Doublure en mémoire : mode démo sans serveur (`memory`) et tests.
class InMemoryCallsRepository implements CallsRepository {
  final Map<String, Call> _calls = {};
  final Map<String, CallTranscript> _transcripts = {};
  final Duration processingDelay;
  int _seq = 0;

  InMemoryCallsRepository({bool seed = true, this.processingDelay = const Duration(seconds: 3)}) {
    if (seed) _seedDemo();
  }

  @override
  Future<List<Call>> list() async =>
      _calls.values.map(_withTranscript).toList()..sort(compareByDateDesc);

  @override
  Future<Call> get(String id) async =>
      _withTranscript(_calls[id] ?? (throw const ApiException('not_found', status: 404)));

  /// Résumé calculé comme le serveur : prête, attendue (Dovetail transcrit) ou absente.
  Call _withTranscript(Call c) {
    final t = _transcripts[c.id];
    final TranscriptSummary summary;
    if (t != null) {
      summary = TranscriptSummary(
        status: TranscriptStatus.ready,
        lines: t.lines.length,
        editedAt: t.editedAt,
        kdrive: t.kdrive,
      );
    } else if (c.status == CallStatus.done && c.dovetailUrl != null) {
      summary = const TranscriptSummary(status: TranscriptStatus.waiting);
    } else {
      summary = TranscriptSummary.none;
    }
    return c.copyWith(transcript: summary);
  }

  void _touch(String id) => _calls[id] = _calls[id]!.copyWith(updatedAt: DateTime.now());

  /// Transcription façon export Dovetail (voix anonymes).
  static CallTranscript demoDovetailTranscript({Map<String, String> names = const {}}) {
    const lines = [
      ('Participant 1', 0.0, 'Bonjour, merci d’avoir pris le temps. On fait un point sur votre dernier voyage ?'),
      ('Participant 2', 6.0, 'Oui, avec plaisir. Globalement c’était très bien, mais la réservation a été compliquée.'),
      ('Participant 1', 14.0, 'Qu’est-ce qui vous a bloqué, concrètement ?'),
      ('Participant 2', 18.0, 'Le paiement en plusieurs fois n’apparaissait qu’à la dernière étape.'),
      ('Participant 1', 27.0, 'D’accord. Et une fois sur place, tout s’est bien passé avec l’agence locale ?'),
      ('Participant 2', 33.0, 'Parfait, le guide était super. Je recommanderais sans hésiter.'),
    ];
    return CallTranscript(
      source: TranscriptSource.dovetail,
      editedAt: null,
      speakers: const ['Participant 1', 'Participant 2'],
      speakerNames: names,
      lines: [
        for (final (i, (speaker, start, text)) in lines.indexed)
          TranscriptLine(id: i, speaker: speaker, start: start, text: text),
      ],
      kdrive: KdriveSync.written,
    );
  }

  static CallTranscript _fromReport(DiarizationReport r) {
    final lines = <TranscriptLine>[];
    for (final u in r.utterances) {
      final last = lines.isEmpty ? null : lines.last;
      if (last != null && last.speaker == u.speaker) {
        lines[lines.length - 1] =
            TranscriptLine(id: last.id, speaker: last.speaker, start: last.start, text: '${last.text} ${u.text}');
      } else {
        lines.add(TranscriptLine(id: lines.length, speaker: u.speaker, start: u.start, text: u.text));
      }
    }
    return CallTranscript(
      source: TranscriptSource.diarization,
      editedAt: null,
      speakers: lines.map((l) => l.speaker).toSet().toList(),
      speakerNames: const {},
      lines: lines,
      kdrive: KdriveSync.written,
    );
  }

  @override
  Future<CallTranscript> getTranscript(String id) async {
    await get(id);
    return _transcripts[id] ?? (throw const ApiException('no_transcript', status: 404));
  }

  @override
  Future<CallTranscript> updateTranscript(String id, TranscriptEdit edit) async {
    final call = await get(id);
    final t = await getTranscript(id);
    final byId = {for (final l in t.lines) l.id: l};
    final deleted = <int>{};
    for (final e in edit.lines) {
      final line = byId[e.id] ?? (throw ApiException('invalid_request', message: 'unknown line ${e.id}', status: 400));
      if (e.deleted) {
        deleted.add(e.id);
        continue;
      }
      final text = e.text?.trim();
      final speaker = e.speaker?.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (text != null && text.isEmpty || speaker != null && speaker.isEmpty) {
        throw const ApiException('invalid_request', status: 400);
      }
      final changed = (text != null && text != line.text) || (speaker != null && speaker != line.speaker);
      byId[e.id] = TranscriptLine(
        id: line.id,
        speaker: speaker ?? line.speaker,
        start: line.start,
        text: text ?? line.text,
        edited: line.edited || changed,
      );
    }
    final names = {...t.speakerNames};
    edit.speakerNames.forEach((label, raw) {
      final name = raw?.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
      if (name.isEmpty || name == label) {
        names.remove(label);
      } else {
        names[label] = name;
      }
    });
    final lines = [for (final l in byId.values) if (!deleted.contains(l.id)) l];
    final saved = _transcripts[id] = CallTranscript(
      source: t.source,
      editedAt: DateTime.now(),
      speakers: lines.map((l) => l.speaker).toSet().toList(),
      speakerNames: names,
      lines: lines,
      kdrive: KdriveSync.written,
    );
    final named = [
      ...edit.speakerNames.values.whereType<String>().where((n) => n.trim().isNotEmpty),
      ...edit.lines.map((l) => l.speaker).whereType<String>(),
    ];
    _calls[id] = call.copyWith(participants: cleanParticipants([...call.participants, ...named]));
    _touch(id);
    return saved;
  }

  /// Démo : même forme que le serveur (une cue par réplique, fin à la suivante).
  @override
  Future<String> transcriptVtt(String id) async {
    final t = await getTranscript(id);
    String time(double s) {
      final d = Duration(milliseconds: (s * 1000).round());
      String two(int n) => n.toString().padLeft(2, '0');
      return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}.'
          '${(d.inMilliseconds % 1000).toString().padLeft(3, '0')}';
    }

    final out = StringBuffer('WEBVTT\n\n');
    for (final (i, l) in t.lines.indexed) {
      final end = i + 1 < t.lines.length ? t.lines[i + 1].start : l.start + 4;
      out
        ..writeln(i + 1)
        ..writeln('${time(l.start)} --> ${time(end)}')
        ..writeln('<v ${t.displayName(l.speaker)}>${l.text}')
        ..writeln();
    }
    return out.toString();
  }

  @override
  Future<Call> refreshTranscript(String id, {bool overwrite = false}) async {
    final call = await get(id);
    if (call.status != CallStatus.done || call.dovetailUrl == null) {
      throw const ApiException('invalid_state', status: 409);
    }
    final existing = _transcripts[id];
    if (existing?.editedAt != null && !overwrite) {
      throw const ApiException('transcript_edited', status: 409);
    }
    // Démo : Dovetail a fini dès qu'on vérifie.
    _transcripts[id] = demoDovetailTranscript(names: existing?.speakerNames ?? const {});
    _touch(id);
    return get(id);
  }

  @override
  Future<Call> create(UploadRequest request) async {
    final id = 'mem-${++_seq}';
    final video = request.file.mimeType.startsWith('video/');
    final call = _build(
      id: id,
      title: (request.title?.trim().isNotEmpty ?? false) ? request.title!.trim() : request.file.name,
      filename: request.file.name,
      contentType: request.file.mimeType,
      size: request.file.size,
      kind: video ? MediaKind.video : MediaKind.audio,
      source: request.source,
      participants: request.participants,
      status: CallStatus.awaitingUpload,
      createdAt: DateTime.now(),
    );
    _calls[id] = call;
    return call;
  }

  @override
  Future<Call> uploadFile(String callId, MediaFile file, {void Function(int sent, int total)? onProgress}) async {
    var sent = 0;
    await for (final chunk in file.openRead()) {
      sent += chunk.length;
      onProgress?.call(sent, file.size);
    }
    final current = await get(callId);
    final meet = current.mediaKind == MediaKind.video && current.sourceHint != SourceHint.other;
    final queued = _build(
      id: current.id,
      title: current.title,
      filename: current.originalFilename,
      contentType: current.contentType,
      size: current.sizeBytes,
      kind: current.mediaKind,
      source: current.sourceHint,
      participants: current.participants,
      folderIds: current.folderIds,
      status: CallStatus.processing,
      createdAt: current.createdAt,
      pipeline: meet ? Pipeline.meet : Pipeline.standard,
      currentStep: CallStep.kdrive,
      steps: {
        CallStep.probe: const StepState(status: StepStatus.done, note: 'analyse du fichier'),
        CallStep.kdrive: const StepState(status: StepStatus.running),
      },
    );
    _calls[callId] = queued;
    Timer(processingDelay, () {
      final done = _calls[callId] = _finished(queued, meet: meet);
      if (meet) _transcripts[callId] = _fromReport(done.diarization!);
    });
    return queued;
  }

  @override
  Future<Call> retry(String id) async {
    final call = await get(id);
    final done = _finished(call, meet: call.pipeline == Pipeline.meet);
    _calls[id] = done;
    return done;
  }

  @override
  Future<Call> rename(String id, String title) async {
    final call = await get(id);
    final clean = title.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.isEmpty) throw const ApiException('invalid_request', message: 'Titre vide', status: 400);
    if (!call.canRename) throw const ApiException('invalid_state', status: 409);
    return _calls[id] = call.copyWith(title: clean, updatedAt: DateTime.now());
  }

  /// Titres « proposés par Claude » en mode démo : les mots les plus présents
  /// dans la transcription, comme la doublure du serveur.
  @override
  Future<List<String>> suggestTitles(String id) async {
    final call = await get(id);
    if (!call.canRename) throw const ApiException('forbidden', status: 403);
    final t = _transcripts[id];
    if (t == null || t.lines.isEmpty) {
      throw const ApiException('no_transcript', message: 'transcription pas encore disponible', status: 409);
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final counts = <String, int>{};
    for (final m in RegExp(r'\p{L}{6,}', unicode: true).allMatches(t.lines.map((l) => l.text).join(' '))) {
      final word = m[0]!.toLowerCase();
      counts[word] = (counts[word] ?? 0) + 1;
    }
    final top = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    final subject = top.isEmpty ? 'Appel' : '${top.first[0].toUpperCase()}${top.first.substring(1)}';
    final who = call.participants.isNotEmpty ? call.participants.first : null;
    final proposed = [
      '$subject — ${top.skip(1).take(2).join(', ')} (démo)',
      who != null ? 'Point avec $who (démo)' : '$subject, suite (démo)',
      '${call.title} — ${subject.toLowerCase()} (démo)',
    ];
    final seen = {call.title.toLowerCase()};
    return [
      for (final title in proposed.map((t) => t.replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r' —\s*$'), '').trim()))
        if (title.isNotEmpty && seen.add(title.toLowerCase())) title,
    ].take(3).toList();
  }

  @override
  Future<Call> importFromDovetail(String url, {List<String> participants = const []}) async {
    final dataId = RegExp(r'/(?:data|notes)/([A-Za-z0-9]{10,40})(?:[/?#]|$)').firstMatch(url.trim())?.group(1) ??
        (RegExp(r'^[A-Za-z0-9]{10,40}$').hasMatch(url.trim()) ? url.trim() : null);
    if (dataId == null) {
      throw const ApiException('invalid_request', message: 'lien Dovetail attendu (…/data/<id>)', status: 400);
    }
    final dovetailUrl = 'https://dovetail.com/data/$dataId';
    if (_calls.values.any((c) => c.dovetailUrl == dovetailUrl)) {
      throw const ApiException('already_imported', status: 409);
    }
    const skipped = StepState(status: StepStatus.skipped, note: 'déjà dans Dovetail');
    final id = 'mem-${++_seq}';
    _transcripts[id] = demoDovetailTranscript();
    _calls[id] = _build(
      id: id,
      title: 'Import Dovetail $dataId',
      filename: '$dataId.mp4',
      contentType: 'video/mp4',
      size: 48 * 1024 * 1024,
      kind: MediaKind.video,
      source: SourceHint.other,
      participants: cleanParticipants(participants),
      status: CallStatus.done,
      createdAt: DateTime.now(),
      pipeline: Pipeline.import,
      duration: 1260,
      steps: const {
        CallStep.download: StepState(status: StepStatus.done, note: '48 Mo récupérés depuis Dovetail'),
        CallStep.probe: StepState(status: StepStatus.done, note: 'déjà transcrit par Dovetail'),
        CallStep.kdrive: StepState(status: StepStatus.done),
        CallStep.transcribe: skipped,
        CallStep.visual: skipped,
        CallStep.fusion: skipped,
        CallStep.dovetail: skipped,
        CallStep.sidecars: StepState(status: StepStatus.done, note: 'transcription.md (export Dovetail)'),
      },
      dovetailUrl: dovetailUrl,
    );
    return _withTranscript(_calls[id]!);
  }

  @override
  Future<Call> updateParticipants(String id, List<String> participants) async {
    final call = await get(id);
    return _calls[id] = call.copyWith(participants: cleanParticipants(participants), updatedAt: DateTime.now());
  }

  @override
  Future<Call> updateFolders(String id, List<String> folderIds) async {
    final call = await get(id);
    return _calls[id] = call.copyWith(folderIds: folderIds.toSet().toList(), updatedAt: DateTime.now());
  }

  @override
  Future<DiarizationReport> previewReview(String id, ReviewDecision decision) async {
    final call = await get(id);
    return _applyMapping(call.diarization ?? _demoReport(blocking: false), decision.mapping);
  }

  @override
  Future<Call> submitReview(String id, ReviewDecision decision) async {
    final call = await get(id);
    final report = decision.mode == ReviewMode.standard
        ? null
        : _applyMapping(call.diarization ?? _demoReport(blocking: false), decision.mapping);
    final done = _finished(call, meet: decision.mode == ReviewMode.meet, report: report);
    _calls[id] = done;
    return done;
  }

  @override
  Future<void> delete(String id) async => _calls.remove(id);

  @override
  Future<List<DovetailProject>> dovetailProjects() async => const [
        DovetailProject(id: 'demo-project', title: 'Entretiens utilisateurs (démo)'),
        DovetailProject(id: 'demo-project-2', title: 'Discovery (démo)'),
      ];

  /// Modèles du « serveur » de démo : les mêmes valeurs par défaut que l'API.
  static const _modelDefaults = {
    ModelKind.assistant: 'claude-opus-5-6',
    ModelKind.vision: 'claude-opus-5-5',
    ModelKind.titles: 'claude-haiku-5-5',
  };
  /// Catalogue de démo, comme la liste de secours du serveur.
  static const _modelCatalog = [
    ModelChoice(id: 'claude-opus-5-6', name: 'Claude Opus 5.6'),
    ModelChoice(id: 'claude-sonnet-5-6', name: 'Claude Sonnet 5.6'),
    ModelChoice(id: 'claude-haiku-5-5', name: 'Claude Haiku 5.5'),
    ModelChoice(id: 'claude-opus-5-5', name: 'Claude Opus 5.5'),
  ];
  final Map<ModelKind, String> _models = {};
  DateTime? _modelsUpdatedAt;

  @override
  Future<ServerModels> serverModels() async => ServerModels(
        byKind: {
          for (final kind in ModelKind.values)
            kind: ServerModel(value: _models[kind] ?? _modelDefaults[kind]!, fallback: _modelDefaults[kind]!),
        },
        available: [
          ..._modelCatalog,
          // Un modèle réglé hors catalogue reste proposé (comme le serveur le fait).
          for (final value in _models.values)
            if (!_modelCatalog.any((m) => m.id == value)) ModelChoice(id: value, name: value),
        ],
        updatedAt: _modelsUpdatedAt,
        updatedBy: _modelsUpdatedAt == null ? null : 'Tim Hofmann',
      );

  @override
  Future<ServerModels> updateServerModels(Map<ModelKind, String?> changes) async {
    for (final change in changes.entries) {
      final value = change.value?.replaceAll(RegExp(r'\s+'), '').toLowerCase() ?? '';
      if (value.isEmpty) {
        _models.remove(change.key);
      } else if (!RegExp(r'^[a-z0-9][a-z0-9.-]{2,63}$').hasMatch(value)) {
        throw const ApiException('invalid_request', message: 'nom de modèle inattendu (ex. claude-haiku-5-5)', status: 400);
      } else {
        _models[change.key] = value;
      }
    }
    _modelsUpdatedAt = DateTime.now();
    return serverModels();
  }

  @override
  Future<ServerInfo> serverInfo() async => const ServerInfo(
        fakeIntegrations: true,
        meetDiarization: true,
        defaultProjectId: 'demo-project',
        maxUploadBytes: 10 * 1024 * 1024 * 1024,
        visionModel: 'démo',
        assistant: true,
        titles: true,
      );

  // ---------------------------------------------------------------------------

  DiarizationReport _applyMapping(DiarizationReport r, Map<String, String?> mapping) {
    String label(String speaker, String fallback) =>
        mapping.containsKey(speaker) ? (mapping[speaker] ?? 'Intervenant $speaker') : fallback;
    return DiarizationReport(
      blocking: false,
      stats: r.stats,
      issues: r.issues.where((i) => i.severity != Severity.blocking).toList(),
      mapping: [
        for (final m in r.mapping)
          SpeakerMapping(
            speaker: m.speaker,
            name: mapping.containsKey(m.speaker) ? mapping[m.speaker] : m.name,
            share: m.share,
            observations: m.observations,
            speakingSeconds: m.speakingSeconds,
            source: mapping.containsKey(m.speaker) ? MappingSource.review : m.source,
            votes: m.votes,
          ),
      ],
      utterances: [
        for (final u in r.utterances)
          ReportUtterance(
            id: u.id,
            start: u.start,
            end: u.end,
            audioSpeaker: u.audioSpeaker,
            speaker: label(u.audioSpeaker, u.speaker),
            source: mapping.containsKey(u.audioSpeaker) ? UtteranceSource.review : u.source,
            text: u.text,
          ),
      ],
    );
  }

  Call _finished(Call c, {required bool meet, DiarizationReport? report}) {
    const done = StepState(status: StepStatus.done);
    const skipped = StepState(status: StepStatus.skipped, note: 'import standard');
    return _build(
      id: c.id,
      title: c.title,
      filename: c.originalFilename,
      contentType: c.contentType,
      size: c.sizeBytes,
      kind: c.mediaKind,
      source: c.sourceHint,
      participants: c.participants,
      folderIds: c.folderIds,
      status: CallStatus.done,
      createdAt: c.createdAt,
      pipeline: meet ? Pipeline.meet : Pipeline.standard,
      duration: c.durationSeconds ?? 1834,
      steps: {
        CallStep.probe: const StepState(status: StepStatus.done, note: 'vidéo Google Meet'),
        CallStep.kdrive: const StepState(status: StepStatus.done, note: '2026/2026-11-14 10h03 Entretien'),
        CallStep.transcribe: meet ? const StepState(status: StepStatus.done, note: '214 énoncés, 3 voix') : skipped,
        CallStep.visual: meet ? const StepState(status: StepStatus.done, note: '180 images analysées') : skipped,
        CallStep.fusion: meet ? done : skipped,
        CallStep.dovetail: StepState(
          status: StepStatus.done,
          note: meet ? '96 blocs de transcription, vidéo rattachée' : 'importé — transcription par Dovetail en cours',
        ),
        CallStep.sidecars: meet ? const StepState(status: StepStatus.done) : skipped,
      },
      diarization: meet ? (report ?? _demoReport(blocking: false)) : null,
      dovetailUrl: 'https://dovetail.com/',
    );
  }

  Call _build({
    required String id,
    required String title,
    required String filename,
    required String contentType,
    required int size,
    required MediaKind kind,
    required SourceHint source,
    required List<String> participants,
    List<String> folderIds = const [],
    required CallStatus status,
    required DateTime createdAt,
    Pipeline? pipeline,
    CallStep? currentStep,
    Map<CallStep, StepState> steps = const {},
    DiarizationReport? diarization,
    double? duration,
    String? error,
    String? dovetailUrl,
  }) =>
      Call(
        id: id,
        title: title,
        originalFilename: filename,
        contentType: contentType,
        sizeBytes: size,
        mediaKind: kind,
        sourceHint: source,
        participants: participants,
        folderIds: folderIds,
        recordedAt: createdAt,
        status: status,
        currentStep: currentStep,
        pipeline: pipeline,
        steps: steps,
        error: error,
        durationSeconds: duration,
        kdriveFolderPath: status == CallStatus.done || status == CallStatus.needsReview
            ? '2026/${createdAt.toIso8601String().substring(0, 10)} $title'
            : null,
        kdriveUrl: null,
        dovetailProjectId: 'demo-project',
        dovetailUrl: dovetailUrl,
        createdAt: createdAt,
        updatedAt: DateTime.now(),
        diarization: diarization,
      );

  DiarizationReport _demoReport({required bool blocking}) {
    const lines = [
      ('A', 'Camille Martin', "Merci d'avoir pris le temps pour cet entretien aujourd'hui."),
      ('B', 'Bruno Diaz', 'Avec plaisir, on a pas mal de choses à raconter sur ce voyage.'),
      ('A', 'Camille Martin', 'Comment avez-vous préparé votre itinéraire ?'),
      ('C', 'Inès Moreau', "On a comparé plusieurs agences avant de choisir un circuit sur mesure."),
      ('B', 'Bruno Diaz', 'Le plus dur, c’était de savoir à qui parler une fois sur place.'),
    ];
    return DiarizationReport(
      blocking: blocking,
      mapping: [
        SpeakerMapping(
          speaker: 'A',
          name: 'Camille Martin',
          share: 0.97,
          observations: 64,
          speakingSeconds: 612,
          source: MappingSource.visual,
          votes: const {'Camille Martin': 58.1, 'Bruno Diaz': 1.8},
        ),
        SpeakerMapping(
          speaker: 'B',
          name: 'Bruno Diaz',
          share: 0.91,
          observations: 71,
          speakingSeconds: 804,
          source: MappingSource.visual,
          votes: const {'Bruno Diaz': 61.3, 'Inès Moreau': 6.1},
        ),
        SpeakerMapping(
          speaker: 'C',
          name: blocking ? null : 'Inès Moreau',
          share: blocking ? 0 : 0.88,
          observations: blocking ? 1 : 22,
          speakingSeconds: 418,
          source: blocking ? MappingSource.none : MappingSource.visual,
          votes: blocking ? const {} : const {'Inès Moreau': 18.2, 'Bruno Diaz': 2.4},
        ),
      ],
      utterances: [
        for (var i = 0; i < lines.length; i++)
          ReportUtterance(
            id: i,
            start: i * 9.0,
            end: i * 9.0 + 8,
            audioSpeaker: lines[i].$1,
            speaker: blocking && lines[i].$1 == 'C' ? 'Intervenant C' : lines[i].$2,
            source: i == 4 ? UtteranceSource.visualOverride : UtteranceSource.cluster,
            text: lines[i].$3,
          ),
      ],
      issues: [
        if (blocking)
          const DiarizationIssue(
            code: 'cluster_no_visual_evidence',
            severity: Severity.blocking,
            speaker: 'C',
            message:
                "Aucun indice visuel fiable pour l'intervenant audio C (23 % du temps de parole) : nom non déterminé.",
          ),
        const DiarizationIssue(
          code: 'utterance_mismatch',
          severity: Severity.info,
          speaker: 'C',
          start: 36,
          names: ['Bruno Diaz'],
          message:
              "À 00:36, l'image montre « Bruno Diaz » qui parle alors que l'audio attribue l'énoncé à « Inès Moreau » : ré-attribué à l’image.",
        ),
      ],
      stats: const DiarizationStats(
        utterances: 214,
        clusters: 3,
        visualSpeakers: ['Bruno Diaz', 'Camille Martin', 'Inès Moreau'],
        observations: 180,
        usableObservations: 162,
        coverage: 0.86,
        overrides: 7,
      ),
    );
  }

  void _seedDemo() {
    final now = DateTime.now();
    final meet = _build(
      id: 'demo-meet',
      title: 'Entretien Camille — retour de voyage',
      filename: 'Entretien Camille (2026-11-14 10:03 GMT+1).mp4',
      contentType: 'video/mp4',
      size: 612 * 1024 * 1024,
      kind: MediaKind.video,
      source: SourceHint.auto,
      participants: const ['Camille Martin'],
      folderIds: const [InMemoryFoldersRepository.demoInterviews],
      status: CallStatus.done,
      createdAt: now.subtract(const Duration(days: 1, hours: 2)),
    );
    _calls['demo-meet'] = _finished(meet, meet: true);
    _transcripts['demo-meet'] = _fromReport(_calls['demo-meet']!.diarization!);

    final review = _build(
      id: 'demo-review',
      title: 'Discovery agence locale',
      filename: 'xyz-abcd-efg (2026-11-13 16:30 GMT+1).mp4',
      contentType: 'video/mp4',
      size: 420 * 1024 * 1024,
      kind: MediaKind.video,
      source: SourceHint.auto,
      participants: const [],
      status: CallStatus.needsReview,
      createdAt: now.subtract(const Duration(hours: 5)),
      pipeline: Pipeline.meet,
      currentStep: CallStep.fusion,
      duration: 2410,
      steps: const {
        CallStep.probe: StepState(status: StepStatus.done, note: 'nom de fichier d’enregistrement Google Meet'),
        CallStep.kdrive: StepState(status: StepStatus.done),
        CallStep.transcribe: StepState(status: StepStatus.done, note: '301 énoncés, 3 voix'),
        CallStep.visual: StepState(status: StepStatus.done, note: '240 images analysées'),
        CallStep.fusion: StepState(status: StepStatus.done, note: '1 bloquante(s), 0 alerte(s)'),
      },
      diarization: _demoReport(blocking: true),
    );
    _calls['demo-review'] = review;

    _calls['demo-audio'] = _finished(
      _build(
        id: 'demo-audio',
        title: 'Appel client Dupont',
        filename: 'appel_client_dupont.m4a',
        contentType: 'audio/mp4',
        size: 38 * 1024 * 1024,
        kind: MediaKind.audio,
        source: SourceHint.auto,
        participants: const [],
        status: CallStatus.done,
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      meet: false,
    );
    _transcripts['demo-audio'] = demoDovetailTranscript();
  }
}
