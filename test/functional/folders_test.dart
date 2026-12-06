import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:transcriptions/core/domain/model/folder.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_folders_repository.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/settings/shared_prefs_settings_repository.dart';
import 'package:transcriptions/infrastructure/providers/folders_providers.dart';
import 'package:transcriptions/main.dart';

import '../support/demo_session.dart';

const _camille = 'Entretien Camille — retour de voyage';
const _discovery = 'Discovery agence locale';
const _dupont = 'Appel client Dupont';

Future<ProviderContainer> _pump(
  WidgetTester tester,
  InMemoryCallsRepository calls,
  InMemoryFoldersRepository folders,
) async {
  await initializeDateFormatting('fr');
  final container = ProviderContainer(
    overrides: [
      settingsRepositoryProvider.overrideWithValue(InMemorySettingsRepository(const ApiSettings(baseUrl: 'memory'))),
      sessionRepositoryProvider.overrideWithValue(demoSessionRepository()),
      callsRepositoryProvider.overrideWithValue(calls),
      foldersRepositoryProvider.overrideWithValue(folders),
    ],
  );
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

Finder _tile(String title) => find.ancestor(of: find.text(title), matching: find.byType(ListTile)).first;

Future<void> _folderAction(WidgetTester tester, String folder, String action) async {
  await tester.tap(find.byTooltip('Actions sur $folder'));
  await _settle(tester);
  await tester.tap(find.text(action));
  await _settle(tester);
}

Future<void> _typeAndSubmit(WidgetTester tester, String name, String button) async {
  await tester.enterText(_dialogField, name);
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, button));
  await _settle(tester);
}

void main() {
  testWidgets('réglages : créer, imbriquer, renommer, déplacer, supprimer', (tester) async {
    final folders = InMemoryFoldersRepository(seed: false);
    final container = await _pump(tester, InMemoryCallsRepository(), folders);
    await tester.tap(find.byTooltip('Réglages'));
    await _settle(tester);
    expect(find.text('Aucun dossier pour l’instant.'), findsOneWidget);

    await tester.tap(find.text('Nouveau dossier'));
    await _settle(tester);
    await _typeAndSubmit(tester, '  Clients  ', 'Créer');
    expect(find.text('Clients'), findsOneWidget);

    await _folderAction(tester, 'Clients', 'Nouveau sous-dossier…');
    expect(find.text('Dans « Clients »'), findsOneWidget);
    await _typeAndSubmit(tester, 'Acme', 'Créer');

    // Homonyme entre frères : refusé, le dialogue reste ouvert avec l'erreur.
    await _folderAction(tester, 'Clients', 'Nouveau sous-dossier…');
    await _typeAndSubmit(tester, 'ACME', 'Créer');
    expect(find.text('Un dossier porte déjà ce nom à cet endroit.'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await _settle(tester);

    await _folderAction(tester, 'Acme', 'Renommer…');
    await _typeAndSubmit(tester, 'Acme SA', 'Renommer');
    expect(find.text('Acme SA'), findsOneWidget);
    expect((await folders.list()).map((f) => f.name), containsAll(['Clients', 'Acme SA']));

    // Déplacer « Clients » : ses propres descendants ne sont pas proposés.
    await _folderAction(tester, 'Clients', 'Déplacer…');
    final dialog = find.byType(AlertDialog);
    expect(find.descendant(of: dialog, matching: find.text('Acme SA')), findsNothing);
    await tester.tap(find.text('Annuler'));
    await _settle(tester);

    await _folderAction(tester, 'Acme SA', 'Déplacer…');
    await tester.tap(find.text('Racine'));
    await _settle(tester);
    expect((await folders.list()).every((f) => f.parentId == null), isTrue);

    await _folderAction(tester, 'Clients', 'Supprimer…');
    expect(find.text('Supprimer « Clients » ?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await _settle(tester);
    expect(find.text('Clients'), findsNothing);
    expect(find.text('Acme SA'), findsOneWidget);
    await _teardown(tester, container);
  });

  testWidgets('ranger un appel dans plusieurs dossiers puis filtrer et rechercher', (tester) async {
    final calls = InMemoryCallsRepository();
    final container = await _pump(tester, calls, InMemoryFoldersRepository());

    // Démo : l'entretien Camille est déjà dans Clients / Entretiens utilisateurs.
    expect(find.text('Clients / Entretiens utilisateurs'), findsOneWidget);

    await tester.tap(_tile(_dupont), buttons: kSecondaryButton); // clic droit
    await _settle(tester);
    await tester.tap(find.text('Dossiers…'));
    await _settle(tester);
    expect(find.text('Ranger dans des dossiers'), findsOneWidget);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Clients'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Équipe'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await _settle(tester);
    expect(find.text('Rangement enregistré'), findsOneWidget);
    expect(find.text('Clients · Équipe'), findsOneWidget);
    expect((await calls.get('demo-audio')).folderIds.toSet(), {
      InMemoryFoldersRepository.demoClients,
      InMemoryFoldersRepository.demoTeam,
    });

    // Filtre « Clients » : sous-dossiers compris.
    await tester.tap(find.byTooltip('Filtrer par dossier'));
    await _settle(tester);
    await tester.tap(find.text('Clients').last);
    await _settle(tester);
    expect(find.text(_camille), findsOneWidget);
    expect(find.text(_dupont), findsOneWidget);
    expect(find.text(_discovery), findsNothing);

    await tester.tap(find.byTooltip('Filtrer par dossier'));
    await _settle(tester);
    await tester.tap(find.text('Non rangés'));
    await _settle(tester);
    expect(find.text(_discovery), findsOneWidget);
    expect(find.text(_camille), findsNothing);

    await tester.tap(find.byTooltip('Retirer le filtre'));
    await _settle(tester);
    expect(find.text(_camille), findsOneWidget);

    // La recherche libre trouve aussi par nom de dossier.
    await tester.enterText(find.widgetWithText(TextField, 'Rechercher un titre, un participant, un dossier'), 'equipe');
    await tester.pump();
    expect(find.text(_dupont), findsOneWidget);
    expect(find.text(_camille), findsNothing);
    await _teardown(tester, container);
  });

  testWidgets('détail : dossiers affichés et modifiables', (tester) async {
    final container = await _pump(tester, InMemoryCallsRepository(), InMemoryFoldersRepository());
    await tester.tap(find.text(_camille));
    await _settle(tester);
    expect(find.text('Clients / Entretiens utilisateurs'), findsOneWidget);

    await tester.tap(find.byTooltip('Dossiers'));
    await _settle(tester);
    bool? checked(String name) => tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, name)).value;
    // Parent d'un dossier coché : tiret, sans être affecté.
    expect(checked('Entretiens utilisateurs'), isTrue);
    expect(checked('Clients'), isNull);
    expect(checked('Équipe'), isFalse);

    await tester.tap(find.widgetWithText(CheckboxListTile, 'Entretiens utilisateurs'));
    await tester.pump();
    expect(checked('Clients'), isFalse);
    // Clic sur un tiret : le parent est coché lui-même.
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Entretiens utilisateurs'));
    await tester.pump();
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Clients'));
    await tester.pump();
    expect(checked('Clients'), isTrue);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Clients'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Entretiens utilisateurs'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Équipe'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await _settle(tester);
    expect(find.text('Équipe'), findsOneWidget);
    expect(find.text('Clients / Entretiens utilisateurs'), findsNothing);
    await _teardown(tester, container);
  });

  testWidgets('archiver un dossier : masqué des listes, ses appels dans « Archivés »', (tester) async {
    final folders = InMemoryFoldersRepository();
    final container = await _pump(tester, InMemoryCallsRepository(), folders);
    expect(find.text(_camille), findsOneWidget);

    // Archiver « Clients » archive aussi « Entretiens utilisateurs » (où est rangé Camille).
    await tester.tap(find.byTooltip('Réglages'));
    await _settle(tester);
    await _folderAction(tester, 'Clients', 'Archiver');
    expect(find.text('archivé avec son parent'), findsNothing);
    expect(find.textContaining('archivé avec son parent'), findsOneWidget);
    await tester.tap(find.byTooltip('Actions sur Entretiens utilisateurs'));
    await _settle(tester);
    expect(
      tester
          .widget<PopupMenuItem<Object?>>(
            find.ancestor(of: find.text('Archiver'), matching: find.byWidgetPredicate((w) => w is PopupMenuItem)),
          )
          .enabled,
      isFalse,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape); // ferme le menu
    await _settle(tester);
    await tester.tap(find.byTooltip('Retour'));
    await _settle(tester);

    expect(find.text(_camille), findsNothing);
    expect(find.text(_dupont), findsOneWidget);
    await tester.tap(find.byTooltip('Filtrer par dossier'));
    await _settle(tester);
    expect(find.text('Clients'), findsNothing);
    await tester.tap(find.text('Archivés'));
    await _settle(tester);
    expect(find.text(_camille), findsOneWidget);
    expect(find.text(_dupont), findsNothing);

    // Ranger : dossier archivé affiché seulement là où l'appel est déjà rangé.
    await tester.tap(_tile(_camille), buttons: kSecondaryButton);
    await _settle(tester);
    await tester.tap(find.text('Dossiers…'));
    await _settle(tester);
    expect(find.widgetWithText(CheckboxListTile, 'Entretiens utilisateurs (archivé)'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await _settle(tester);

    // Désarchivé : plus dans « Archivés », de retour dans la liste.
    await folders.setArchived(InMemoryFoldersRepository.demoClients, false);
    container.invalidate(folderTreeProvider);
    await _settle(tester);
    expect(find.text(_camille), findsNothing);
    await tester.tap(find.byTooltip('Retirer le filtre'));
    await _settle(tester);
    expect(find.text(_camille), findsOneWidget);
    await _teardown(tester, container);
  });

  testWidgets('partager un dossier, et quitter un dossier partagé avec soi', (tester) async {
    final folders = InMemoryFoldersRepository()
      ..seedFolder(const Folder(id: 'shared-acme', name: 'Acme (Alice)', isOwner: false, ownerName: 'Alice Martin'));
    final container = await _pump(tester, InMemoryCallsRepository(), folders);
    await tester.tap(find.byTooltip('Réglages'));
    await _settle(tester);

    // Partager « Équipe » par numéro de mobile.
    await _folderAction(tester, 'Équipe', 'Partager…');
    expect(find.text('Partager « Équipe »'), findsOneWidget);
    expect(find.text('Partagé avec personne pour l’instant.'), findsOneWidget);
    await tester.enterText(_dialogField, '06 12');
    await tester.tap(find.widgetWithText(FilledButton, 'Partager'));
    await _settle(tester);
    expect(find.text('Numéro de mobile français attendu (06 ou 07).'), findsOneWidget);
    await tester.enterText(_dialogField, '06 22 22 22 22');
    await tester.tap(find.widgetWithText(FilledButton, 'Partager'));
    await _settle(tester);
    expect(find.byTooltip('Retirer le partage'), findsOneWidget);
    expect((await folders.shares(InMemoryFoldersRepository.demoTeam)).single.phoneNumber, '+33622222222');
    await tester.tap(find.text('Fermer'));
    await _settle(tester);
    expect(find.textContaining('partagé avec 1 personne'), findsOneWidget);

    // Dossier partagé avec le compte : lecture seule, seule action « Quitter ».
    expect(find.textContaining('partagé par Alice Martin, lecture seule'), findsOneWidget);
    await tester.tap(find.byTooltip('Actions sur Acme (Alice)'));
    await _settle(tester);
    expect(find.text('Renommer…'), findsNothing);
    expect(find.text('Partager…'), findsNothing);
    await tester.tap(find.text('Quitter le partage…'));
    await _settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Quitter'));
    await _settle(tester);
    expect(find.text('Acme (Alice)'), findsNothing);
    await _teardown(tester, container);
  });
}
