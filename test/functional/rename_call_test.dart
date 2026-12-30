import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/settings/shared_prefs_settings_repository.dart';
import 'package:transcriptions/main.dart';

import '../support/demo_session.dart';

const _camille = 'Entretien Camille — retour de voyage';

/// kDrive / Dovetail refusent le renommage.
class _RenameFails extends InMemoryCallsRepository {
  @override
  Future<Call> rename(String id, String title) async =>
      throw const ApiException('rename_failed', message: 'kdrive error (403): forbidden', status: 502);
}

/// Titres proposés par Claude (`POST /calls/:id/title-suggestions`).
class _Proposes extends InMemoryCallsRepository {
  final List<String> titles;

  /// La première demande échoue (modèle indisponible, quota).
  final bool failFirst;
  int asked = 0;

  _Proposes(this.titles, {this.failFirst = false});

  @override
  Future<List<String>> suggestTitles(String id) async {
    asked++;
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (failFirst && asked == 1) throw const ApiException('titles_unavailable', status: 502);
    return titles;
  }
}

/// Serveur sans abonnement ni clé Claude : `GET /config` annonce `titles: false`.
class _NoClaude extends _Proposes {
  _NoClaude() : super(const ['jamais demandé']);

  @override
  Future<ServerInfo> serverInfo() async => const ServerInfo(
        fakeIntegrations: true,
        meetDiarization: true,
        defaultProjectId: 'demo-project',
        maxUploadBytes: 10 * 1024 * 1024 * 1024,
        visionModel: 'démo',
        assistant: true,
        titles: false,
      );
}

Future<ProviderContainer> _pump(WidgetTester tester, CallsRepository repo) async {
  await initializeDateFormatting('fr');
  final container = ProviderContainer(overrides: [
    settingsRepositoryProvider.overrideWithValue(InMemorySettingsRepository(const ApiSettings(baseUrl: 'memory'))),
    sessionRepositoryProvider.overrideWithValue(demoSessionRepository()),
    callsRepositoryProvider.overrideWithValue(repo),
  ]);
  await bootstrap(container);
  await tester.binding.setSurfaceSize(const Size(1200, 1600));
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

/// Clic droit sur la ligne [title] puis « Renommer… ».
Future<void> _openRenameFromList(WidgetTester tester, String title) async {
  final tile = find.ancestor(of: find.text(title), matching: find.byType(ListTile));
  await tester.tap(tile, buttons: kSecondaryButton);
  await _settle(tester);
  await tester.tap(find.text('Renommer…'));
  await _settle(tester);
}

Finder get _dialogField => find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));

void main() {
  testWidgets('renommer depuis la liste met à jour la ligne', (tester) async {
    final repo = InMemoryCallsRepository();
    final container = await _pump(tester, repo);

    await _openRenameFromList(tester, _camille);
    expect(find.text('Renommer l’appel'), findsOneWidget);
    await tester.enterText(_dialogField, '  Camille   — Islande  ');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Renommer'));
    await _settle(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Camille — Islande'), findsOneWidget);
    expect(find.text(_camille), findsNothing);
    expect(find.text('Renommé en « Camille — Islande »'), findsOneWidget);
    expect((await repo.list()).map((c) => c.title), contains('Camille — Islande'));
    await _teardown(tester, container);
  });

  testWidgets('renommer depuis le détail (Entrée pour valider) met à jour le titre', (tester) async {
    final container = await _pump(tester, InMemoryCallsRepository());

    await tester.tap(find.text(_camille));
    await _settle(tester);
    await tester.tap(find.byTooltip('Renommer'));
    await _settle(tester);
    await tester.enterText(_dialogField, 'Camille — Islande');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _settle(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.widgetWithText(AppBar, 'Camille — Islande'), findsOneWidget);
    await _teardown(tester, container);
  });

  testWidgets('titre inchangé ou vide : bouton inactif ; échec serveur affiché dans le dialogue', (tester) async {
    final container = await _pump(tester, _RenameFails());

    await _openRenameFromList(tester, _camille);
    FilledButton button() => tester.widget(find.widgetWithText(FilledButton, 'Renommer'));
    expect(button().onPressed, isNull, reason: 'titre inchangé');
    await tester.enterText(_dialogField, '   ');
    await tester.pump();
    expect(button().onPressed, isNull, reason: 'titre vide');

    await tester.enterText(_dialogField, 'Nouveau titre');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Renommer'));
    await _settle(tester);

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('Échec du renommage'), findsOneWidget);
    expect(find.text(_camille), findsWidgets);
    await _teardown(tester, container);
  });

  testWidgets('titres proposés : attente, puis un clic reprend le titre dans le champ', (tester) async {
    final repo = _Proposes(const ['Camille — réservation à revoir', 'Tunnel de réservation : abandons']);
    final container = await _pump(tester, repo);

    await tester.tap(find.ancestor(of: find.text(_camille), matching: find.byType(ListTile)),
        buttons: kSecondaryButton);
    await _settle(tester);
    await tester.tap(find.text('Renommer…'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Claude lit la transcription…'), findsOneWidget, reason: 'demandé dès l’ouverture');

    await _settle(tester);
    expect(find.text('Titres proposés'), findsOneWidget);
    expect(find.byType(ActionChip), findsNWidgets(2));

    await tester.tap(find.widgetWithText(ActionChip, 'Tunnel de réservation : abandons'));
    await tester.pump();
    expect(tester.widget<TextField>(_dialogField).controller!.text, 'Tunnel de réservation : abandons');

    await tester.tap(find.widgetWithText(FilledButton, 'Renommer'));
    await _settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Tunnel de réservation : abandons'), findsOneWidget);
    expect(repo.asked, 1, reason: 'une seule demande par ouverture');
    await _teardown(tester, container);
  });

  testWidgets('rien à proposer : sans transcription, et sans Claude côté serveur', (tester) async {
    final sansTranscription = _Proposes(const ['jamais demandé']);
    var container = await _pump(tester, sansTranscription);
    await _openRenameFromList(tester, 'Discovery agence locale');
    expect(find.text('Renommer l’appel'), findsOneWidget);
    expect(find.text('Titres proposés'), findsNothing);
    expect(sansTranscription.asked, 0);
    await _teardown(tester, container);

    final sansClaude = _NoClaude();
    container = await _pump(tester, sansClaude);
    await _openRenameFromList(tester, _camille);
    expect(find.text('Titres proposés'), findsNothing);
    expect(find.byType(ActionChip), findsNothing);
    await _teardown(tester, container);

    // Claude n'a rien trouvé à proposer : le dire plutôt que faire disparaître le bloc.
    container = await _pump(tester, _Proposes(const []));
    await _openRenameFromList(tester, _camille);
    expect(find.text('Aucun titre à proposer.'), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
    await _teardown(tester, container);
  });

  testWidgets('proposition en échec : message discret, réessai à la demande', (tester) async {
    final repo = _Proposes(const ['Retour de voyage — réservation'], failFirst: true);
    final container = await _pump(tester, repo);

    await _openRenameFromList(tester, _camille);
    expect(find.text('Proposition indisponible pour le moment.'), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);

    await tester.tap(find.widgetWithText(TextButton, 'Réessayer'));
    await _settle(tester);
    expect(find.widgetWithText(ActionChip, 'Retour de voyage — réservation'), findsOneWidget);
    expect(repo.asked, 2);

    // Le renommage à la main reste possible quoi qu'il arrive.
    await tester.enterText(_dialogField, 'Titre écrit à la main');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Renommer'));
    await _settle(tester);
    expect(find.text('Titre écrit à la main'), findsOneWidget);
    await _teardown(tester, container);
  });
}
