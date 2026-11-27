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

/// Démonte l'arbre puis le container : annule les minuteries de rafraîchissement.
Future<void> _teardown(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox());
  container.dispose();
  await tester.pump();
}

void main() {
  testWidgets("l'accueil liste les appels avec leur statut", (tester) async {
    final container = await _pump(tester, InMemoryCallsRepository());
    expect(find.text('Déposez vos enregistrements d’appels ici'), findsOneWidget);
    expect(find.text('Entretien Camille — retour de voyage'), findsOneWidget);
    expect(find.text('Discovery agence locale'), findsOneWidget);
    // Statut en icône, libellé en infobulle.
    expect(find.byTooltip('À valider'), findsOneWidget);
    expect(find.byTooltip('Terminé'), findsNWidgets(2));
    await _teardown(tester, container);
  });

  testWidgets('valider une diarisation bloquée envoie le mapping saisi', (tester) async {
    final repo = InMemoryCallsRepository();
    final container = await _pump(tester, repo);

    await tester.tap(find.text('Discovery agence locale'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(find.text('Diarisation à valider'), findsOneWidget);
    expect(find.textContaining('Aucun indice visuel fiable'), findsWidgets);

    // La voix C n'a pas de nom : on la nomme.
    final fieldC = find.widgetWithText(TextField, 'Voix C · 6 min 58 de parole');
    expect(fieldC, findsOneWidget);
    await tester.enterText(fieldC, 'Inès Moreau');
    await tester.tap(find.text('Valider et envoyer vers Dovetail'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));

    final call = await repo.get('demo-review');
    expect(call.status, CallStatus.done);
    expect(call.diarization!.mapping.firstWhere((m) => m.speaker == 'C').name, 'Inès Moreau');
    expect(find.text('Diarisation à valider'), findsNothing);
    await _teardown(tester, container);
  });
}
