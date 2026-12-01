import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/domain/services/playback_progress.repository.dart';
import 'package:transcriptions/infrastructure/playback/playback_progress_store.dart';

part 'playback_providers.g.dart';

@Riverpod(keepAlive: true)
PlaybackProgressRepository playbackProgressRepository(Ref ref) => SharedPrefsPlaybackProgress();

/// Fin d'écoute : dans les dernières secondes, la position est effacée (appel écouté).
const playbackEndMargin = Duration(seconds: 30);

/// Positions de lecture par appel (reprise, barre de progression de l'accueil).
@Riverpod(keepAlive: true)
class PlaybackProgresses extends _$PlaybackProgresses {
  @override
  Future<Map<String, PlaybackProgress>> build() => ref.read(playbackProgressRepositoryProvider).load();

  Future<void> _write(Map<String, PlaybackProgress> next) async {
    if (!ref.mounted) return;
    state = AsyncData(next);
    await ref.read(playbackProgressRepositoryProvider).save(next);
  }

  /// Enregistre [position] ; au début ou près de la fin, la position est effacée.
  Future<void> record(String callId, Duration position, Duration duration) async {
    if (!ref.mounted) return; // app fermée : la dernière position enregistrée fait foi
    final current = await future;
    final atEnd = duration > Duration.zero && position >= duration - playbackEndMargin;
    if (position < const Duration(seconds: 5) || atEnd) {
      if (current.containsKey(callId)) await _write({...current}..remove(callId));
      return;
    }
    await _write({...current, callId: PlaybackProgress(position, duration)});
  }
}
