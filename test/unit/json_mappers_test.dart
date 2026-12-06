import 'package:flutter_test/flutter_test.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/diarization.dart';
import 'package:transcriptions/core/domain/model/transcript.dart';
import 'package:transcriptions/infrastructure/api/json_mappers.dart';

void main() {
  test('callFromJson lit un appel diarisé (snake_case → enums)', () {
    final call = callFromJson({
      'id': 'c1',
      'title': 'Entretien',
      'original_filename': 'Entretien.mp4',
      'content_type': 'video/mp4',
      'size_bytes': 1024,
      'media_kind': 'video',
      'source_hint': 'meet',
      'participants': ['Camille'],
      'recorded_at': '2026-11-14T09:03:00.000Z',
      'status': 'needs_review',
      'current_step': 'fusion',
      'pipeline': 'meet',
      'steps': {
        'visual': {'status': 'running', 'progress': 3, 'total': 12},
        'unknown_step': {'status': 'done'},
      },
      'duration_seconds': 120.5,
      'kdrive': {'folder_path': '2026/x', 'file_id': 1, 'url': null},
      'dovetail': {'project_id': 'p', 'data_id': null, 'url': null},
      'created_at': '2026-11-14T09:04:00.000Z',
      'updated_at': '2026-11-14T09:05:00.000Z',
      'diarization': {
        'blocking': true,
        'mapping': [
          {'speaker': 'A', 'name': null, 'share': 0, 'observations': 0, 'speaking_seconds': 30, 'source': 'none', 'votes': {}},
        ],
        'utterances': [
          {'id': 0, 'start': 0, 'end': 4, 'audio_speaker': 'A', 'speaker': 'Intervenant A', 'source': 'visual_override', 'text': 'Bonjour'},
        ],
        'issues': [
          {'code': 'cluster_no_visual_evidence', 'severity': 'blocking', 'message': 'm', 'speaker': 'A'},
        ],
        'stats': {'utterances': 1, 'clusters': 1, 'visual_speakers': [], 'observations': 4, 'usable_observations': 0, 'coverage': 0, 'overrides': 0},
      },
    });

    expect(call.status, CallStatus.needsReview);
    expect(call.currentStep, CallStep.fusion);
    expect(call.pipeline, Pipeline.meet);
    expect(call.stepState(CallStep.visual).fraction, 0.25);
    expect(call.steps.length, 1);
    expect(call.diarization!.blocking, isTrue);
    expect(call.diarization!.utterances.single.source, UtteranceSource.visualOverride);
    expect(call.diarization!.issues.single.severity, Severity.blocking);
    expect(call.isActive, isFalse);
  });

  test('reviewToJson', () {
    expect(
      reviewToJson(const ReviewDecision(mapping: {'A': 'Camille', 'B': null}, applyVisualOverrides: false)),
      {'mode': 'meet', 'mapping': {'A': 'Camille', 'B': null}, 'apply_visual_overrides': false},
    );
  });

  test("callFromJson lit un import Dovetail (pipeline import, étape download)", () {
    final call = callFromJson({
      'id': 'c2',
      'title': 'Cadrage',
      'original_filename': 'a.mov',
      'content_type': 'video/quicktime',
      'size_bytes': 10,
      'media_kind': 'video',
      'source_hint': 'other',
      'participants': [],
      'status': 'processing',
      'current_step': 'download',
      'pipeline': 'import',
      'steps': {
        'download': {'status': 'running', 'note': 'téléchargement : 42 %'},
      },
      'kdrive': {'folder_path': null, 'file_id': null, 'url': null},
      'dovetail': {'project_id': 'p', 'data_id': 'd', 'url': 'https://x.dovetail.com/data/d'},
      'created_at': '2026-11-14T09:04:00.000Z',
      'updated_at': '2026-11-14T09:05:00.000Z',
    });
    expect(call.pipeline, Pipeline.import);
    expect(call.currentStep, CallStep.download);
    expect(call.stepState(CallStep.download).note, 'téléchargement : 42 %');
  });

  test('transcription : résumé dans l’appel, contenu, corrections', () {
    final call = callFromJson({
      'id': 'c3',
      'transcript': {'status': 'ready', 'lines': 12, 'edited_at': '2026-11-26T10:00:00Z', 'kdrive': 'pending'},
    });
    expect(call.transcript.status, TranscriptStatus.ready);
    expect(call.transcript.lines, 12);
    expect(call.transcript.kdrive, KdriveSync.pending);
    expect(callFromJson({'id': 'c4'}).transcript.status, TranscriptStatus.none);

    final t = transcriptFromJson({
      'source': 'dovetail',
      'edited_at': null,
      'speakers': [
        {'label': 'Participant 1', 'name': 'Léa'},
        {'label': 'Participant 2', 'name': null},
      ],
      'speaker_names': {'Participant 1': 'Léa'},
      'lines': [
        {'id': 0, 'speaker': 'Participant 1', 'start': 3723, 'text': 'Bonjour', 'edited': true},
      ],
      'kdrive': {'status': 'failed', 'at': null, 'error': 'kDrive indisponible'},
    });
    expect(t.speakers, ['Participant 1', 'Participant 2']);
    expect(t.displayName('Participant 1'), 'Léa');
    expect(t.displayName('Participant 2'), 'Participant 2');
    expect(t.lines.single.start, 3723);
    expect(t.lines.single.edited, isTrue);
    expect(t.kdrive, KdriveSync.failed);
    expect(t.kdriveError, 'kDrive indisponible');

    expect(
      transcriptEditToJson(const TranscriptEdit(
        speakerNames: {'Participant 2': null},
        lines: [LineEdit(0, text: 'Salut'), LineEdit(1, deleted: true, text: 'ignoré')],
      )),
      {
        'speaker_names': {'Participant 2': null},
        'lines': [
          {'id': 0, 'text': 'Salut'},
          {'id': 1, 'deleted': true},
        ],
      },
    );
  });

  test('compareByDateDesc : date d’enregistrement, sinon de création, la plus récente d’abord', () {
    Call at(String id, {String? recorded, required String created}) =>
        callFromJson({'id': id, 'recorded_at': recorded, 'created_at': created});
    final calls = [
      at('ancien', recorded: '2026-10-02T18:30:00Z', created: '2026-11-26T10:00:00Z'),
      at('sans-date', created: '2026-11-20T10:00:00Z'),
      at('recent', recorded: '2026-11-25T20:20:00Z', created: '2026-11-25T22:00:00Z'),
    ]..sort(compareByDateDesc);
    expect(calls.map((c) => c.id), ['recent', 'sans-date', 'ancien']);
  });

  test('partage : rôle et propriétaire des dossiers et des appels', () {
    final owned = folderFromJson({'id': 'f1', 'name': 'Clients', 'role': 'owner', 'shared_with': 2});
    expect(owned.isOwner, isTrue);
    expect(owned.sharedWith, 2);

    final shared = folderFromJson({
      'id': 'f2',
      'name': 'Acme',
      'parent_id': null,
      'role': 'guest',
      'owner': {'id': 'u1', 'first_name': 'Alice', 'last_name': 'Martin'},
      'shared_with': 0,
    });
    expect(shared.isOwner, isFalse);
    expect(shared.ownerName, 'Alice Martin');

    // Serveur d'avant le partage : tout appartient au compte connecté.
    expect(folderFromJson({'id': 'f3', 'name': 'Ancien'}).isOwner, isTrue);

    final share = folderShareFromJson({
      'user_id': 'u2',
      'first_name': 'Bob',
      'last_name': 'Durand',
      'phone_number': '+33622222222',
    });
    expect((share.userId, share.name, share.phoneNumber), ('u2', 'Bob Durand', '+33622222222'));
  });
}
