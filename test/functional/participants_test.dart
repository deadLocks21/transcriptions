import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

const _camille = 'Entretien Camille — retour de voyage';
const _discovery = 'Discovery agence locale';
const _dupont = 'Appel client Dupont';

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

Finder get _dialogField => find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));

Future<void> _openParticipantsFromList(WidgetTester tester, String title) async {
  final tile = find.ancestor(of: find.text(title), matching: find.byType(ListTile));
  await tester.longPress(tile); // appui long (mobile)
  await _settle(tester);
  await tester.tap(find.text('Participants…'));
  await _settle(tester);
}

Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(find.widgetWithText(TextField, 'Rechercher un titre, un participant, un dossier'), query);
  await tester.pump();
}

void main() {
  testWidgets('saisir les participants après coup : virgule, Entrée, suggestion d’un autre point', (tester) async {
    final repo = InMemoryCallsRepository();
    final container = await _pump(tester, repo);

    await _openParticipantsFromList(tester, _dupont);
    expect(find.text('Qui était présent ?'), findsOneWidget);
    await tester.enterText(_dialogField, 'Bruno Diaz, ');
    await tester.pump();
    await tester.enterText(_dialogField, 'Lucie');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    // « Camille Martin » est déjà présente sur un autre point : proposée dès « cam ».
    await tester.enterText(_dialogField, 'cam');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.widgetWithText(InputChip, 'Camille Martin'), findsOneWidget);

    await tester.tap(find.byTooltip('Retirer Lucie'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await _settle(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Bruno Diaz, Camille Martin'), findsOneWidget);
    final dupont = (await repo.list()).firstWhere((c) => c.title == _dupont);
    expect(dupont.participants, ['Bruno Diaz', 'Camille Martin']);
    await _teardown(tester, container);
  });

  testWidgets('modifier les participants depuis le détail', (tester) async {
    final container = await _pump(tester, InMemoryCallsRepository());

    await tester.tap(find.text(_camille));
    await _settle(tester);
    await tester.tap(find.byTooltip('Participants'));
    await _settle(tester);
    expect(find.widgetWithText(InputChip, 'Camille Martin'), findsOneWidget);
    await tester.enterText(_dialogField, 'Inès Moreau');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await _settle(tester);

    expect(find.text('Camille Martin, Inès Moreau'), findsOneWidget);
    await _teardown(tester, container);
  });

  testWidgets('rechercher par participant, sans tenir compte des accents ni de la casse', (tester) async {
    final repo = InMemoryCallsRepository();
    final dupont = (await repo.list()).firstWhere((c) => c.title == _dupont);
    await repo.updateParticipants(dupont.id, ['Inès Moreau', 'Camille Martin']);
    final container = await _pump(tester, repo);

    await _search(tester, 'INES');
    expect(find.text(_dupont), findsOneWidget);
    expect(find.text(_camille), findsNothing);
    expect(find.text(_discovery), findsNothing);

    // Camille est sur deux points ; avec Inès, un seul.
    await _search(tester, 'camille');
    expect(find.text(_dupont), findsOneWidget);
    expect(find.text(_camille), findsOneWidget);
    await _search(tester, 'camille inès');
    expect(find.text(_camille), findsNothing);

    await _search(tester, 'personne');
    expect(find.text('Aucun appel ne correspond à « personne ».'), findsOneWidget);
    await tester.tap(find.byTooltip('Effacer la recherche'));
    await tester.pump();
    expect(find.text(_discovery), findsOneWidget);
    await _teardown(tester, container);
  });
}
