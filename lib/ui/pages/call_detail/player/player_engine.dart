import 'package:flutter/widgets.dart';
import 'package:transcriptions/core/domain/model/media_source.dart';

/// Abstraction du lecteur (`media_kit` en production) : permet de tester
/// l'écran sans le pipeline multimédia natif.
abstract class PlayerEngine {
  Future<void> open(MediaSource source);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setRate(double rate);
  Future<void> dispose();

  Stream<Duration> get positionStream;
  Stream<Duration> get durationStream;
  Stream<bool> get playingStream;
  Stream<bool> get bufferingStream;
  Stream<String> get errorStream;

  /// Image de la vidéo (sans commandes : l'app fournit les siennes).
  Widget get surface;
}
