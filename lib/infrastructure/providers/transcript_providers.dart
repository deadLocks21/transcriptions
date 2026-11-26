import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/domain/model/transcript.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';

part 'transcript_providers.g.dart';

/// Transcription d'un appel et ses corrections (texte, voix, suppression).
@Riverpod(retry: retryUntilServerBack)
class CallTranscriptController extends _$CallTranscriptController {
  @override
  Future<CallTranscript> build(String callId) => ref.watch(callsRepositoryProvider).getTranscript(callId);

  /// Enregistre [edit] ; l'état reprend la version du serveur. Lève en cas de refus.
  Future<void> apply(TranscriptEdit edit) async {
    final saved = await ref.read(callsRepositoryProvider).updateTranscript(callId, edit);
    state = AsyncData(saved);
    ref.invalidate(callDetailProvider(callId));
    ref.invalidate(callsProvider);
  }

  /// Relit Dovetail (« Vérifier maintenant » / « Recharger depuis Dovetail »).
  Future<void> refresh({bool overwrite = false}) async {
    await ref.read(callsRepositoryProvider).refreshTranscript(callId, overwrite: overwrite);
    ref.invalidate(callDetailProvider(callId));
    ref.invalidate(callsProvider);
    ref.invalidateSelf();
  }
}
