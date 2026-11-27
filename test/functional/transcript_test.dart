import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/model/transcript.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/core/domain/services/file_saver.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/settings/shared_prefs_settings_repository.dart';
import 'package:transcriptions/main.dart';

import '../support/demo_session.dart';

const _dupont = 'Appel client Dupont';

class _Audio implements MediaFile {
  @override
  String get name => 'point-equipe.m4a';
  @override
  int get size => 0;
  @override
  String get mimeType => 'audio/mp4';
  @override
  Stream<List<int>> openRead() => const Stream.empty();
  @override
  Future<T> withAccess<T>(Future<T> Function() body) => body();
}

class _FakeSaver implements FileSaver {
  final saved = <(String, String, String)>[];

  @override
  Future<String?> save(String fileName, Uint8List bytes, {required String extension}) async {
    saved.add((fileName, extension, utf8.decode(bytes)));
    return '/Users/demo/Downloads/$fileName';
  }
}

Future<ProviderContainer> _pump(WidgetTester tester, CallsRepository repo, {FileSaver? saver}) async {
  await initializeDateFormatting('fr');
  final container = ProviderContainer(
    overrides: [
      settingsRepositoryProvider.overrideWithValue(InMemorySettingsRepository(const ApiSettings(baseUrl: 'memory'))),
      sessionRepositoryProvider.overrideWithValue(demoSessionRepository()),
      callsRepositoryProvider.overrideWithValue(repo),
      if (saver != null) fileSaverProvider.overrideWithValue(saver),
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

Future<CallTranscript> _transcriptOf(CallsRepository repo, String title) async =>
    repo.getTranscript((await repo.list()).firstWhere((c) => c.title == title).id);

void main() {
  testWidgets('nommer les voix, corriger, réattribuer et supprimer des répliques', (tester) async {
    final repo = InMemoryCallsRepository();
    final container = await _pump(tester, repo);
    await tester.tap(find.text(_dupont));
    await _settle(tester);

    expect(find.text('6 répliques · transcrite par Dovetail'), findsOneWidget);
    expect(find.text('kDrive à jour'), findsOneWidget);
    expect(find.text('Participant 1'), findsNWidgets(3));

    // Voix nommée : remplace le libellé partout et rejoint les participants.
    await tester.tap(find.byTooltip('Plus d’actions'));
    await _settle(tester);
    await tester.tap(find.text('Nommer les voix…'));
    await _settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Nom de « Participant 1 »'), 'Léa Dupont');
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await _settle(tester);
    expect(find.text('Léa Dupont'), findsNWidgets(4)); // 3 répliques + participants de l'en-tête
    expect(find.text('Participant 1'), findsNothing);
    expect((await repo.list()).firstWhere((c) => c.title == _dupont).participants, ['Léa Dupont']);

    // Correction du texte.
    await tester.tap(find.byTooltip('Corriger la réplique').first);
    await _settle(tester);
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Bonjour, merci d’avoir pris le temps. On fait un point sur votre dernier voyage ?',
      ),
      'Bonjour, merci d’être là.',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await _settle(tester);
    expect(find.text('Bonjour, merci d’être là.'), findsOneWidget);
    expect(find.textContaining('corrigée le'), findsOneWidget);
    expect(find.byTooltip('Corrigée dans l’app'), findsOneWidget);

    // Réattribution de la deuxième réplique à la voix nommée.
    await tester.tap(find.byTooltip('Changer l’intervenant de cette réplique').at(1));
    await _settle(tester);
    await tester.tap(find.text('Léa Dupont').last);
    await _settle(tester);
    expect((await _transcriptOf(repo, _dupont)).lines[1].speaker, 'Participant 1');

    // Suppression, avec confirmation.
    await tester.tap(find.byTooltip('Supprimer la réplique').last);
    await _settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await _settle(tester);
    expect((await _transcriptOf(repo, _dupont)).lines, hasLength(5));

    // Recherche dans la transcription, sans accents.
    await tester.enterText(find.widgetWithText(TextField, 'Rechercher dans la transcription'), 'RESERVATION');
    await tester.pump();
    expect(find.text('1 réplique(s) trouvée(s)'), findsOneWidget);
    await _teardown(tester, container);
  });

  testWidgets('en attente de Dovetail, puis « Vérifier maintenant »', (tester) async {
    final repo = InMemoryCallsRepository(processingDelay: Duration.zero);
    final created = await repo.create(UploadRequest(file: _Audio(), title: 'Point équipe'));
    await repo.uploadFile(created.id, _Audio());
    await tester.pump(const Duration(milliseconds: 10)); // horloge simulée : fin du traitement
    expect((await repo.get(created.id)).transcript.status, TranscriptStatus.waiting);

    final container = await _pump(tester, repo);
    await tester.tap(find.text('Point équipe'));
    await _settle(tester);
    expect(find.textContaining('Dovetail transcrit l’enregistrement'), findsOneWidget);

    await tester.tap(find.text('Vérifier maintenant'));
    await _settle(tester);
    expect(find.text('6 répliques · transcrite par Dovetail'), findsOneWidget);
    await _teardown(tester, container);
  });

  testWidgets('télécharger les sous-titres .vtt, avec les noms des voix', (tester) async {
    final repo = InMemoryCallsRepository();
    final dupont = (await repo.list()).firstWhere((c) => c.title == _dupont);
    await repo.updateTranscript(dupont.id, const TranscriptEdit(speakerNames: {'Participant 1': 'Léa Dupont'}));
    final saver = _FakeSaver();
    final container = await _pump(tester, repo, saver: saver);
    await tester.tap(find.text(_dupont));
    await _settle(tester);

    await tester.tap(find.byTooltip('Plus d’actions'));
    await _settle(tester);
    await tester.tap(find.text('Télécharger les sous-titres (.vtt)'));
    await _settle(tester);
    final (name, extension, content) = saver.saved.single;
    expect(name, 'Appel client Dupont.vtt');
    expect(extension, 'vtt');
    expect(content, startsWith('WEBVTT\n\n1\n00:00:00.000 --> 00:00:06.000\n<v Léa Dupont>Bonjour'));
    expect(find.text('Sous-titres enregistrés : /Users/demo/Downloads/Appel client Dupont.vtt'), findsOneWidget);
    await _teardown(tester, container);
  });
}
