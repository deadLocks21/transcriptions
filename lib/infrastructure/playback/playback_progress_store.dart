import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:transcriptions/core/domain/services/playback_progress.repository.dart';

/// Positions de lecture dans les préférences de l'app (propres à l'appareil).
class SharedPrefsPlaybackProgress implements PlaybackProgressRepository {
  static const _key = 'transcriptions.playback_progress';

  @override
  Future<Map<String, PlaybackProgress>> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return {};
    return (jsonDecode(raw) as Map).map((id, v) {
      final m = (v as Map).cast<String, dynamic>();
      return MapEntry(
        id as String,
        PlaybackProgress(Duration(milliseconds: m['p'] as int? ?? 0), Duration(milliseconds: m['d'] as int? ?? 0)),
      );
    });
  }

  @override
  Future<void> save(Map<String, PlaybackProgress> all) async => (await SharedPreferences.getInstance()).setString(
    _key,
    jsonEncode({
      for (final MapEntry(key: id, value: p) in all.entries)
        id: {'p': p.position.inMilliseconds, 'd': p.duration.inMilliseconds},
    }),
  );
}

class InMemoryPlaybackProgress implements PlaybackProgressRepository {
  Map<String, PlaybackProgress> saved;

  InMemoryPlaybackProgress([Map<String, PlaybackProgress>? initial]) : saved = {...?initial};

  @override
  Future<Map<String, PlaybackProgress>> load() async => {...saved};

  @override
  Future<void> save(Map<String, PlaybackProgress> all) async => saved = {...all};
}
