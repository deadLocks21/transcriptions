import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/settings/shared_prefs_settings_repository.dart';
import 'package:transcriptions/main.dart';

import '../support/demo_session.dart';

/// Le serveur refuse le modèle demandé.
class _RefusesModels extends InMemoryCallsRepository {
  @override
  Future<ServerModels> updateServerModels(Map<ModelKind, String?> changes) async =>
      throw const ApiException('invalid_request', message: 'nom de modèle inattendu', status: 400);
}

Future<ProviderContainer> _openSettings(
  WidgetTester tester,
  InMemoryCallsRepository repo, {
  bool phone = false,
}) async {
  await initializeDateFormatting('fr');
  final container = ProviderContainer(overrides: [
    settingsRepositoryProvider.overrideWithValue(InMemorySettingsRepository(const ApiSettings(baseUrl: 'memory'))),
    sessionRepositoryProvider.overrideWithValue(demoSessionRepository()),
    callsRepositoryProvider.overrideWithValue(repo),
  ]);
  await bootstrap(container);
  if (phone) {
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = const Size(390 * 3, 1600 * 3);
    addTearDown(tester.view.reset);
  } else {
    await tester.binding.setSurfaceSize(const Size(1200, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TranscriptionsApp()));
  await tester.pump();
  await tester.tap(find.byTooltip('Réglages'));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  return container;
}

Future<void> _teardown(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox());
  container.dispose();
  await tester.pump();
}

Finder _dropdown(ModelKind kind) => find.byKey(Key('model-${kind.name}'));
Finder get _save => find.widgetWithText(FilledButton, 'Enregistrer');

/// Ouvre la liste d'un usage et choisit l'entrée dont le libellé est [label].
Future<void> _pick(WidgetTester tester, ModelKind kind, String label) async {
  await tester.tap(_dropdown(kind));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

Future<void> _tapSave(WidgetTester tester) async {
  await tester.tap(_save);
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('modèles : choisis dans la liste, puis rendus au serveur', (tester) async {
    final repo = InMemoryCallsRepository();
    final container = await _openSettings(tester, repo);

    expect(find.text('Modèles Claude'), findsOneWidget);
    // Rien de réglé : chaque usage suit le serveur, et le bouton n'a rien à faire.
    expect(find.text('Réglage du serveur · claude-haiku-5-5'), findsOneWidget);
    expect(tester.widget<FilledButton>(_save).onPressed, isNull);

    await _pick(tester, ModelKind.titles, 'Claude Sonnet 5.6');
    await _tapSave(tester);

    expect(find.text('Modèles enregistrés'), findsOneWidget);
    expect((await repo.serverModels())[ModelKind.titles].value, 'claude-sonnet-5-6');
    expect((await repo.serverModels())[ModelKind.assistant].isDefault, isTrue, reason: 'un seul usage changé');
    expect(find.textContaining('Modifié par Tim Hofmann'), findsOneWidget);
    expect(tester.widget<FilledButton>(_save).onPressed, isNull);

    // Retour au modèle réglé sur le serveur.
    await _pick(tester, ModelKind.titles, 'Réglage du serveur · claude-haiku-5-5');
    await _tapSave(tester);
    expect((await repo.serverModels())[ModelKind.titles].isDefault, isTrue);
    await _teardown(tester, container);
  });

  testWidgets('« Autre… » : identifiant saisi à la main pour un modèle non listé', (tester) async {
    final repo = InMemoryCallsRepository();
    final container = await _openSettings(tester, repo);

    await _pick(tester, ModelKind.assistant, 'Autre…');
    expect(find.byKey(const Key('model-assistant-libre')), findsOneWidget);
    expect(tester.widget<FilledButton>(_save).onPressed, isNull, reason: 'champ vide : rien à enregistrer');

    await tester.enterText(find.byKey(const Key('model-assistant-libre')), 'claude-fable-5-2');
    await tester.pump();
    await _tapSave(tester);

    expect((await repo.serverModels())[ModelKind.assistant].value, 'claude-fable-5-2');
    // Le serveur le renvoie dans la liste : il reste proposé.
    expect((await repo.serverModels()).available.map((m) => m.id), contains('claude-fable-5-2'));
    await _teardown(tester, container);
  });

  testWidgets('modèle refusé par le serveur : message, réglage inchangé', (tester) async {
    final repo = _RefusesModels();
    final container = await _openSettings(tester, repo);

    await _pick(tester, ModelKind.vision, 'Claude Opus 5.6');
    await _tapSave(tester);

    expect(find.textContaining('Enregistrement refusé'), findsOneWidget);
    expect((await repo.serverModels())[ModelKind.vision].isDefault, isTrue);
    await _teardown(tester, container);
  });

  testWidgets('mobile : les listes tiennent dans la largeur du téléphone', (tester) async {
    final container = await _openSettings(tester, InMemoryCallsRepository(), phone: true);

    await tester.dragUntilVisible(_dropdown(ModelKind.titles), find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Réglage du serveur · claude-haiku-5-5'), findsOneWidget);
    await _teardown(tester, container);
  });
}
