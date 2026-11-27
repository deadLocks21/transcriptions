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

void main() {
  testWidgets('coller des liens Dovetail : les bons sont importés, les autres restent avec leur erreur', (tester) async {
    final repo = InMemoryCallsRepository(seed: false);
    final container = await _pump(tester, repo);

    await tester.tap(find.text('Importer depuis Dovetail'));
    await _settle(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Liens des transcriptions'),
      'https://team.dovetail.com/data/66HPejqFFwHjITR64rkaYi\nhttps://exemple.fr/pas-dovetail',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Participants (optionnel)'), 'Camille, Inès');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Importer 2 liens'));
    await _settle(tester);

    // Le lien invalide reste dans le champ, avec son erreur.
    expect(find.text('1 import(s) lancé(s). À corriger :'), findsOneWidget);
    expect(find.text('https://exemple.fr/pas-dovetail — lien Dovetail attendu (…/data/…)'), findsOneWidget);
    final imported = (await repo.list()).single;
    expect(imported.pipeline, Pipeline.import);
    expect(imported.participants, ['Camille', 'Inès']);

    // Réimporter le même lien est refusé.
    await tester.enterText(
      find.widgetWithText(TextField, 'Liens des transcriptions'),
      'https://team.dovetail.com/data/66HPejqFFwHjITR64rkaYi',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Importer'));
    await _settle(tester);
    expect(find.textContaining('déjà importé'), findsOneWidget);

    await tester.tap(find.text('Fermer'));
    await _settle(tester);
    expect(find.text('Import Dovetail 66HPejqFFwHjITR64rkaYi'), findsOneWidget);

    // Le détail ne montre que les étapes d'un import.
    await tester.tap(find.text('Import Dovetail 66HPejqFFwHjITR64rkaYi'));
    await _settle(tester);
    expect(find.text('Récupération depuis Dovetail'), findsOneWidget);
    expect(find.text('Envoi vers Dovetail'), findsNothing);
    await _teardown(tester, container);
  });
}
