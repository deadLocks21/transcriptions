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

Finder _field(ModelKind kind) => find.byKey(Key('model-${kind.name}'));
String _textOf(WidgetTester tester, ModelKind kind) => tester.widget<TextField>(_field(kind)).controller!.text;
Finder get _save => find.widgetWithText(FilledButton, 'Enregistrer');

void main() {
  testWidgets('modèles du serveur : affichés, changés, puis remis par défaut', (tester) async {
    final repo = InMemoryCallsRepository();
    final container = await _openSettings(tester, repo);

    expect(find.text('Modèles Claude'), findsOneWidget);
    expect(_textOf(tester, ModelKind.assistant), 'claude-opus-5-6');
    expect(_textOf(tester, ModelKind.titles), 'claude-haiku-5-5');
    expect(find.textContaining('serveur : claude-opus-5-5'), findsOneWidget, reason: 'défaut annoncé');
    expect(tester.widget<FilledButton>(_save).onPressed, isNull, reason: 'rien n’a changé');

    await tester.enterText(_field(ModelKind.titles), 'claude-sonnet-5-6');
    await tester.pump();
    await tester.tap(_save);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.text('Modèles enregistrés'), findsOneWidget);
    expect((await repo.serverModels())[ModelKind.titles].value, 'claude-sonnet-5-6');
    expect((await repo.serverModels())[ModelKind.assistant].value, 'claude-opus-5-6');
    expect(find.textContaining('Modifié par Tim Hofmann'), findsOneWidget);
    expect(tester.widget<FilledButton>(_save).onPressed, isNull);

    // Champ vidé : retour au modèle réglé sur le serveur.
    await tester.enterText(_field(ModelKind.titles), '');
    await tester.pump();
    await tester.tap(_save);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect((await repo.serverModels())[ModelKind.titles].isDefault, isTrue);
    expect(_textOf(tester, ModelKind.titles), 'claude-haiku-5-5');
    await _teardown(tester, container);
  });

  testWidgets('modèle refusé par le serveur : message, réglage inchangé', (tester) async {
    final repo = _RefusesModels();
    final container = await _openSettings(tester, repo);

    await tester.enterText(_field(ModelKind.assistant), 'pas un modèle');
    await tester.pump();
    await tester.tap(_save);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.textContaining('Enregistrement refusé'), findsOneWidget);
    expect((await repo.serverModels())[ModelKind.assistant].isDefault, isTrue);
    await _teardown(tester, container);
  });

  testWidgets('mobile : les champs tiennent dans la largeur du téléphone', (tester) async {
    final container = await _openSettings(tester, InMemoryCallsRepository(), phone: true);

    await tester.dragUntilVisible(_field(ModelKind.titles), find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(_textOf(tester, ModelKind.titles), 'claude-haiku-5-5');
    await _teardown(tester, container);
  });
}
