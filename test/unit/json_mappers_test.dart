import 'package:flutter_test/flutter_test.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/diarization.dart';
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
}
