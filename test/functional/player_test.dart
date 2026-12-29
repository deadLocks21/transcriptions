import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:transcriptions/core/domain/model/media_source.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/core/domain/services/playback_progress.repository.dart';
import 'package:transcriptions/infrastructure/playback/playback_progress_store.dart';
import 'package:transcriptions/infrastructure/providers/playback_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/settings/shared_prefs_settings_repository.dart';
import 'package:transcriptions/main.dart';
import 'package:transcriptions/ui/pages/call_detail/player/call_player.controller.dart';
import 'package:transcriptions/ui/pages/call_detail/player/player_engine.dart';
import 'package:transcriptions/ui/pages/call_detail/transcript_section.widget.dart';
import 'package:transcriptions/ui/router/app_router.dart';

import '../support/demo_session.dart';

const _dupont = 'Appel client Dupont';
const _dupontId = 'demo-audio';

/// Moteur simulé : enregistre les ordres, émet les états à la demande.
class _FakeEngine implements PlayerEngine {
  final calls = <String>[];
  MediaSource? opened;
  final _position = StreamController<Duration>.broadcast();
  final _duration = StreamController<Duration>.broadcast();
  final _playing = StreamController<bool>.broadcast();

  void emitPosition(Duration d) => _position.add(d);

  @override
  Future<void> open(MediaSource source) async {
    opened = source;
    calls.add('open');
    _duration.add(const Duration(minutes: 1));
  }

  @override
  Future<void> play() async {
    calls.add('play');
    _playing.add(true);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _playing.add(false);
  }

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek ${position.inSeconds}');
    _position.add(position);
  }

  @override
  Future<void> setRate(double rate) async => calls.add('rate $rate');

  @override
  Future<void> dispose() async => calls.add('dispose');

  @override
  Stream<Duration> get positionStream => _position.stream;
  @override
  Stream<Duration> get durationStream => _duration.stream;
  @override
  Stream<bool> get playingStream => _playing.stream;
  @override
  Stream<bool> get bufferingStream => const Stream.empty();
  @override
  Stream<String> get errorStream => const Stream.empty();
  @override
  Widget get surface => const SizedBox();
}

Future<ProviderContainer> _pump(WidgetTester tester, {_FakeEngine? engine, InMemoryPlaybackProgress? progress}) async {
  await initializeDateFormatting('fr');
  final container = ProviderContainer(
    overrides: [
      settingsRepositoryProvider.overrideWithValue(InMemorySettingsRepository(const ApiSettings(baseUrl: 'memory'))),
      sessionRepositoryProvider.overrideWithValue(demoSessionRepository()),
      callsRepositoryProvider.overrideWithValue(InMemoryCallsRepository()),
      playbackProgressRepositoryProvider.overrideWithValue(progress ?? InMemoryPlaybackProgress()),
      if (engine != null) ...[
        playerEngineFactoryProvider.overrideWithValue(() => engine),
        callMediaSourceProvider(_dupontId).overrideWithValue(
          MediaSource(
            Uri.parse('http://api.test/calls/$_dupontId/media'),
            headers: const {'Authorization': 'Bearer jwt'},
          ),
        ),
      ],
    ],
  );
  await bootstrap(container);
  await tester.binding.setSurfaceSize(const Size(1200, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TranscriptionsApp()));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return container;
}

Future<void> _teardown(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox());
  container.dispose();
  await tester.pump();
}

Future<void> _settle(WidgetTester tester) => tester.pumpAndSettle(const Duration(milliseconds: 100));

void main() {
  testWidgets('citation de l’assistant : réplique en évidence, lecture à partir de cet instant', (tester) async {
    final engine = _FakeEngine();
    // Position enregistrée : l'instant cité passe devant.
    final container = await _pump(
      tester,
      engine: engine,
      progress: InMemoryPlaybackProgress({
        _dupontId: const PlaybackProgress(Duration(seconds: 40), Duration(minutes: 1)),
      }),
    );
    final lines = (await container.read(callsRepositoryProvider).getTranscript(_dupontId)).lines;
    final cited = lines[1];
    container.read(goRouterProvider).push(AppRoutes.call(_dupontId, at: Duration(seconds: cited.start.floor())));
    await _settle(tester);

    expect(tester.widget<TranscriptSection>(find.byType(TranscriptSection)).startAt!.inSeconds, cited.start.floor());
    expect(find.byKey(citedLineKey), findsOneWidget);
    expect(find.descendant(of: find.byKey(citedLineKey), matching: find.textContaining(cited.text)), findsOneWidget);
    expect(engine.calls, isEmpty);
    await tester.tap(find.byTooltip('Lire'));
    await _settle(tester);
    expect(engine.calls, ['open', 'seek ${cited.start.floor()}', 'play']);
    await _teardown(tester, container);
  });

  testWidgets('lire l’enregistrement, avancer depuis la transcription, changer la vitesse', (tester) async {
    final engine = _FakeEngine();
    final container = await _pump(tester, engine: engine);
    await tester.tap(find.text(_dupont));
    await _settle(tester);

    // Rien n'est ouvert avant la première lecture.
    expect(engine.calls, isEmpty);
    await tester.tap(find.byTooltip('Lire'));
    await _settle(tester);
    expect(engine.calls, ['open', 'play']);
    expect(engine.opened!.headers, {'Authorization': 'Bearer jwt'});
    expect(find.byTooltip('Pause'), findsOneWidget);

    // Horodatage de la transcription : lecture à partir de cet instant.
    await tester.tap(find.byTooltip('Lire à partir de 00:14'));
    await _settle(tester);
    expect(engine.calls.sublist(2), ['seek 14', 'play']);

    // Réplique en cours surlignée.
    final highlighted = find.byKey(currentLineKey);
    expect(highlighted, findsOneWidget);
    expect(
      find.descendant(of: highlighted, matching: find.text('Qu’est-ce qui vous a bloqué, concrètement ?')),
      findsOneWidget,
    );
    engine.emitPosition(const Duration(seconds: 20));
    await _settle(tester);
    expect(
      find.descendant(
        of: highlighted,
        matching: find.text('Le paiement en plusieurs fois n’apparaissait qu’à la dernière étape.'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Vitesse de lecture'));
    await _settle(tester);
    await tester.tap(find.text('1,5×').last);
    await _settle(tester);
    expect(engine.calls.last, 'rate 1.5');

    await tester.tap(find.byTooltip('Pause'));
    await _settle(tester);
    expect(engine.calls.last, 'pause');

    // Quitter le détail libère le lecteur.
    await tester.tap(find.byTooltip('Retour'));
    await _settle(tester);
    expect(engine.calls.last, 'dispose');
    await _teardown(tester, container);
  });

  testWidgets('mode démo (sans serveur) : pas de lecteur', (tester) async {
    final container = await _pump(tester);
    await tester.tap(find.text(_dupont));
    await _settle(tester);
    expect(find.byTooltip('Lire'), findsNothing);
    expect(find.byTooltip('Lire à partir de 00:14'), findsNothing);
    await _teardown(tester, container);
  });

  testWidgets('progression gardée sur l’appareil : reprise, depuis le début, barre de l’accueil', (tester) async {
    final progress = InMemoryPlaybackProgress();
    var engine = _FakeEngine();
    var container = await _pump(tester, engine: engine, progress: progress);
    await tester.tap(find.text(_dupont));
    await _settle(tester);
    expect(find.textContaining('Reprise à'), findsNothing);

    await tester.tap(find.byTooltip('Lire'));
    await _settle(tester);
    engine.emitPosition(const Duration(seconds: 20));
    await _settle(tester);
    await tester.tap(find.byTooltip('Pause'));
    await _settle(tester);
    expect(progress.saved[_dupontId]!.position, const Duration(seconds: 20));
    expect(progress.saved[_dupontId]!.duration, const Duration(minutes: 1));

    // Accueil : part écoutée.
    await tester.tap(find.byTooltip('Retour'));
    await _settle(tester);
    expect(find.byTooltip('Écouté jusqu’à 00:20'), findsOneWidget);
    await _teardown(tester, container);

    // Nouveau lancement de l'app : reprise proposée, appliquée à la lecture.
    engine = _FakeEngine();
    container = await _pump(tester, engine: engine, progress: progress);
    await tester.tap(find.text(_dupont));
    await _settle(tester);
    expect(find.text('Reprise à 00:20'), findsOneWidget);
    await tester.tap(find.byTooltip('Lire'));
    await _settle(tester);
    expect(engine.calls, ['open', 'seek 20', 'play']);
    expect(find.text('Reprise à 00:20'), findsNothing);
    await _teardown(tester, container);

    // « Depuis le début » ignore la position enregistrée.
    engine = _FakeEngine();
    container = await _pump(tester, engine: engine, progress: progress);
    await tester.tap(find.text(_dupont));
    await _settle(tester);
    await tester.tap(find.text('Depuis le début'));
    await _settle(tester);
    expect(engine.calls, ['open', 'seek 0', 'play']);
    await _teardown(tester, container);
  });

  test('début et fin d’écoute : position effacée', () async {
    final progress = InMemoryPlaybackProgress({
      _dupontId: const PlaybackProgress(Duration(minutes: 5), Duration(minutes: 30)),
    });
    final container = ProviderContainer(overrides: [playbackProgressRepositoryProvider.overrideWithValue(progress)]);
    addTearDown(container.dispose);
    final notifier = container.read(playbackProgressesProvider.notifier);
    await notifier.record('a', const Duration(minutes: 10), const Duration(minutes: 30));
    expect(progress.saved.keys, {_dupontId, 'a'});
    await notifier.record('a', const Duration(minutes: 29, seconds: 45), const Duration(minutes: 30)); // fin
    await notifier.record(_dupontId, const Duration(seconds: 2), const Duration(minutes: 30)); // revenu au début
    expect(progress.saved, isEmpty);
  });
}
