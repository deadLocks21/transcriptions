import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_folders_repository.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/settings/shared_prefs_settings_repository.dart';
import 'package:transcriptions/main.dart';

import '../support/demo_session.dart';

const _camille = 'Entretien Camille — retour de voyage';
const _dupont = 'Appel client Dupont';

/// Largeur de téléphone (< 600 px).
Future<ProviderContainer> _pumpPhone(WidgetTester tester) async {
  await initializeDateFormatting('fr');
  final container = ProviderContainer(
    overrides: [
      settingsRepositoryProvider.overrideWithValue(InMemorySettingsRepository(const ApiSettings(baseUrl: 'memory'))),
      sessionRepositoryProvider.overrideWithValue(demoSessionRepository()),
      callsRepositoryProvider.overrideWithValue(InMemoryCallsRepository()),
      foldersRepositoryProvider.overrideWithValue(InMemoryFoldersRepository()),
    ],
  );
  await bootstrap(container);
  tester.view
    ..devicePixelRatio = 3
    ..physicalSize = const Size(390 * 3, 1600 * 3);
  addTearDown(tester.view.reset);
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
  testWidgets('mobile : filtre des dossiers dans un panneau, filtre actif affiché sous la recherche', (tester) async {
    final container = await _pumpPhone(tester);
    expect(find.text('Tous les dossiers'), findsNothing); // pas de pastille de filtre sur mobile

    await tester.tap(find.byTooltip('Filtrer par dossier'));
    await _settle(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Entretiens utilisateurs')));
    await _settle(tester);

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.widgetWithText(InputChip, 'Clients / Entretiens utilisateurs'), findsOneWidget);
    expect(find.text(_camille), findsOneWidget);
    expect(find.text(_dupont), findsNothing);

    await tester.tap(find.byTooltip('Retirer le filtre'));
    await _settle(tester);
    expect(find.text(_dupont), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _teardown(tester, container);
  });

  testWidgets('mobile : actions du détail regroupées dans un menu', (tester) async {
    final container = await _pumpPhone(tester);
    await tester.tap(find.text(_camille));
    await _settle(tester);

    expect(find.byTooltip('Participants'), findsNothing);
    await tester.tap(find.byTooltip('Actions'));
    await _settle(tester);
    expect(find.text('Dossiers…'), findsOneWidget);
    expect(find.text('Renommer…'), findsOneWidget);
    await tester.tap(find.text('Participants…'));
    await _settle(tester);
    expect(find.text('Qui était présent ?'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _teardown(tester, container);
  });

  testWidgets('mobile : transcription lisible sans débordement, actions dans le menu', (tester) async {
    final container = await _pumpPhone(tester);
    await tester.tap(find.text(_dupont));
    await _settle(tester);
    expect(find.text('6 répliques · transcrite par Dovetail'), findsOneWidget);
    await tester.tap(find.byTooltip('Plus d’actions'));
    await _settle(tester);
    expect(find.text('Nommer les voix…'), findsOneWidget);
    expect(find.text('Télécharger les sous-titres (.vtt)'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _teardown(tester, container);
  });
}
