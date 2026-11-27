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
}
