import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:transcriptions/core/domain/model/media_source.dart';
import 'package:transcriptions/ui/pages/call_detail/player/player_engine.dart';

/// [PlayerEngine] de production : mpv via `media_kit`, lecture en flux HTTP
/// (le serveur relaie kDrive avec `Range`, pour avancer sans tout télécharger).
class MediaKitPlayerEngine implements PlayerEngine {
  final Player _player = Player(configuration: const PlayerConfiguration(logLevel: MPVLogLevel.warn));
  late final VideoController _controller = VideoController(
    _player,
    // Linux : décodage et rendu logiciels (cf. kidflix, interop GL peu fiable).
    configuration: VideoControllerConfiguration(
      hwdec: Platform.isLinux ? 'no' : null,
      enableHardwareAcceleration: !Platform.isLinux,
    ),
  );
  late final Widget _surface = Video(controller: _controller, controls: NoVideoControls);

  @override
  Future<void> open(MediaSource source) =>
      _player.open(Media(source.url.toString(), httpHeaders: source.headers), play: false);

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setRate(double rate) => _player.setRate(rate);

  @override
  Future<void> dispose() => _player.dispose();

  @override
  Stream<Duration> get positionStream => _player.stream.position;

  @override
  Stream<Duration> get durationStream => _player.stream.duration;

  @override
  Stream<bool> get playingStream => _player.stream.playing;

  @override
  Stream<bool> get bufferingStream => _player.stream.buffering;

  @override
  Stream<String> get errorStream => _player.stream.error;

  @override
  Widget get surface => _surface;
}
