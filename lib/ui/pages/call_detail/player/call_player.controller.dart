import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/domain/model/media_source.dart';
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

  const CallPlayerState({
    this.opened = false,
    this.playing = false,
    this.buffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.rate = 1,
    this.error,
    this.surface,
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
  }) => CallPlayerState(
    opened: opened ?? this.opened,
    playing: playing ?? this.playing,
    buffering: buffering ?? this.buffering,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    rate: rate ?? this.rate,
    error: error == null ? this.error : error(),
    surface: surface ?? this.surface,
  );
}

/// Lecteur d'un appel, partagé par le lecteur et la transcription (clic sur un
/// horodatage → lecture à cet instant). Le flux n'est ouvert qu'à la première
/// lecture : rien n'est chargé tant qu'on n'écoute pas.
@riverpod
class CallPlayer extends _$CallPlayer {
  PlayerEngine? _engine;
  final _subs = <StreamSubscription<Object?>>[];

  @override
  CallPlayerState build(String callId) {
    ref.onDispose(() {
      for (final s in _subs) {
        s.cancel();
      }
      _engine?.dispose();
    });
    return const CallPlayerState();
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
      engine.positionStream.listen((p) => _set((s) => s.copyWith(position: p))),
      engine.durationStream.listen((d) => _set((s) => s.copyWith(duration: d))),
      engine.playingStream.listen((p) => _set((s) => s.copyWith(playing: p))),
      engine.bufferingStream.listen((b) => _set((s) => s.copyWith(buffering: b))),
      engine.errorStream.listen((e) => _set((s) => s.copyWith(error: () => e))),
    ]);
    _set((s) => s.copyWith(opened: true, surface: engine.surface, error: () => null));
    await engine.open(source);
    if (state.rate != 1) await engine.setRate(state.rate);
    return engine;
  }

  Future<void> play() async => (await _open())?.play();

  Future<void> pause() async => _engine?.pause();

  Future<void> toggle() => state.playing ? pause() : play();

  Future<void> seek(Duration position) async {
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
