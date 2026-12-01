/// Position de lecture d'un appel, gardée sur l'appareil (pas sur le serveur).
class PlaybackProgress {
  final Duration position;
  final Duration duration;

  const PlaybackProgress(this.position, this.duration);

  /// Part écoutée (0–1), 0 si la durée est inconnue.
  double get fraction =>
      duration > Duration.zero ? (position.inMilliseconds / duration.inMilliseconds).clamp(0, 1).toDouble() : 0;
}

abstract interface class PlaybackProgressRepository {
  Future<Map<String, PlaybackProgress>> load();
  Future<void> save(Map<String, PlaybackProgress> all);
}
