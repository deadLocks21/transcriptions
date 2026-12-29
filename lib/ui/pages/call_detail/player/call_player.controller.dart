import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/domain/model/media_source.dart';
import 'package:transcriptions/infrastructure/providers/playback_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/ui/pages/call_detail/player/media_kit_player_engine.dart';
import 'package:transcriptions/ui/pages/call_detail/player/player_engine.dart';

part 'call_player.controller.g.dart';

/// Fabrique du moteur de lecture (remplacée dans les tests).
@Riverpod(keepAlive: true)
PlayerEngine Function() playerEngineFactory(Ref ref) => MediaKitPlayerEngine.new;

/// Flux de l'enregistrement (`GET /calls/:id/media`) avec les en-têtes de session ;
/// null en mode démo (pas de serveur).
@riverpod
MediaSource? callMediaSource(Ref ref, String callId) {
  final settings = ref.watch(apiSettingsControllerProvider).value;
  if (settings == null || !settings.isConfigured || settings.isMemory) return null;
  final session = ref.watch(currentSessionProvider);
  final base = settings.baseUrl.replaceAll(RegExp(r'/+$'), '');
  return MediaSource(
    Uri.parse('$base/calls/${Uri.encodeComponent(callId)}/media'),
    headers: {if (session != null) 'Authorization': 'Bearer ${session.jwt}', 'X-Device-Id': ?session?.device.id},
  );
}

class CallPlayerState {
  final bool opened;
  final bool playing;
  final bool buffering;
  final Duration position;
  final Duration duration;
  final double rate;
  final String? error;

  /// Image de la vidéo, une fois le flux ouvert.
  final Widget? surface;

  /// Position enregistrée sur l'appareil : la lecture y reprend.
  final Duration? resumeAt;

  const CallPlayerState({
    this.opened = false,
    this.playing = false,
    this.buffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.rate = 1,
    this.error,
    this.surface,
    this.resumeAt,
  });

  CallPlayerState copyWith({
    bool? opened,
    bool? playing,
    bool? buffering,
    Duration? position,
    Duration? duration,
    double? rate,
    String? Function()? error,
    Widget? surface,
    Duration? Function()? resumeAt,
  }) => CallPlayerState(
    opened: opened ?? this.opened,
    playing: playing ?? this.playing,
    buffering: buffering ?? this.buffering,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    rate: rate ?? this.rate,
    error: error == null ? this.error : error(),
    surface: surface ?? this.surface,
    resumeAt: resumeAt == null ? this.resumeAt : resumeAt(),
  );
}

/// Lecteur d'un appel, partagé par le lecteur et la transcription (clic sur un
/// horodatage → lecture à cet instant). Le flux n'est ouvert qu'à la première
/// lecture : rien n'est chargé tant qu'on n'écoute pas.
@riverpod
class CallPlayer extends _$CallPlayer {
  PlayerEngine? _engine;
  final _subs = <StreamSubscription<Object?>>[];
  late PlaybackProgresses _progress;

  /// Lecture déjà lancée (ou position choisie) : la reprise automatique ne s'applique plus.
  bool _started = false;

  /// Lecteur calé sur un instant cité : la position enregistrée ne le remplace pas.
  bool _cued = false;
  Duration _lastSaved = Duration.zero;

  /// Copies de la position et de la durée : `state` est illisible pendant la libération.
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  static const _saveEvery = Duration(seconds: 5);

  @override
  CallPlayerState build(String callId) {
    _progress = ref.read(playbackProgressesProvider.notifier);
    ref.read(playbackProgressesProvider.future).then((saved) {
      final p = saved[callId];
      if (p != null && !_started && !_cued) _set((s) => s.copyWith(resumeAt: () => p.position, position: p.position));
    });
    ref.onDispose(() {
      // En quittant l'appel ; différé : un autre provider ne se modifie pas pendant la libération.
      if (_started && _opened) {
        final (progress, id, position, duration) = (_progress, callId, _position, _duration);
        Future.microtask(() => progress.record(id, position, duration));
      }
      for (final s in _subs) {
        s.cancel();
      }
      _engine?.dispose();
    });
    return const CallPlayerState();
  }

  /// Position enregistrée sur l'appareil (seulement si la lecture a été lancée).
  void _save() {
    if (!_started || !_opened) return;
    _lastSaved = _position;
    _progress.record(callId, _position, _duration);
  }

  bool get _opened => _engine != null;

  void _onPosition(Duration p) {
    _position = p;
    _set((s) => s.copyWith(position: p));
    if (state.playing && (p - _lastSaved).abs() >= _saveEvery) _save();
  }

  void _set(CallPlayerState Function(CallPlayerState s) change) {
    if (ref.mounted) state = change(state);
  }

  Future<PlayerEngine?> _open() async {
    if (_engine != null) return _engine;
    final source = ref.read(callMediaSourceProvider(callId));
    if (source == null) return null;
    final engine = _engine = ref.read(playerEngineFactoryProvider)();
    _subs.addAll([
      engine.positionStream.listen(_onPosition),
      engine.durationStream.listen((d) {
        _duration = d;
        _set((s) => s.copyWith(duration: d));
      }),
      engine.playingStream.listen((p) {
        _set((s) => s.copyWith(playing: p));
        if (!p) _save(); // pause
      }),
      engine.bufferingStream.listen((b) => _set((s) => s.copyWith(buffering: b))),
      engine.errorStream.listen((e) => _set((s) => s.copyWith(error: () => e))),
    ]);
    _set((s) => s.copyWith(opened: true, surface: engine.surface, error: () => null));
    await engine.open(source);
    if (state.rate != 1) await engine.setRate(state.rate);
    return engine;
  }

  /// Lecture ; la première fois, reprend à la position enregistrée.
  Future<void> play() async {
    final engine = await _open();
    if (engine == null) return;
    if (!_started) {
      _started = true;
      final resume = state.resumeAt;
      if (resume != null) await engine.seek(resume);
    }
    await engine.play();
  }

  /// Cale la première lecture sur [position], sans ouvrir le flux.
  void cue(Duration position) {
    if (_started) return;
    _cued = true;
    _set((s) => s.copyWith(resumeAt: () => position, position: position));
  }

  /// Ignore la position enregistrée.
  Future<void> restart() async {
    _set((s) => s.copyWith(resumeAt: () => null));
    await playFrom(Duration.zero);
  }

  Future<void> pause() async => _engine?.pause();

  Future<void> toggle() => state.playing ? pause() : play();

  Future<void> seek(Duration position) async {
    _started = true;
    _set((s) => s.copyWith(position: position)); // curseur réactif pendant le chargement
    await (await _open())?.seek(position);
  }

  /// Depuis la transcription : lecture à partir de [position].
  Future<void> playFrom(Duration position) async {
    await seek(position);
    await play();
  }

  Future<void> setRate(double rate) async {
    _set((s) => s.copyWith(rate: rate));
    await _engine?.setRate(rate);
  }
}
