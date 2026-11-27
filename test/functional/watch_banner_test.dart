import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/model/watched_folder.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/providers/watch_providers.dart';
import 'package:transcriptions/infrastructure/settings/shared_prefs_settings_repository.dart';
import 'package:transcriptions/infrastructure/watch/watched_folders_store.dart';
import 'package:transcriptions/main.dart';

import '../support/fake_recording_source.dart';
import '../support/demo_session.dart';

final _now = DateTime(2026, 11, 27, 10);

Future<(ProviderContainer, InMemoryCallsRepository, InMemoryWatchedFolders)> _pump(
  WidgetTester tester,
  FakeRecordingSource source,
) async {
  await initializeDateFormatting('fr');
  final calls = InMemoryCallsRepository(seed: false, processingDelay: Duration.zero);
  final store = InMemoryWatchedFolders([
    const WatchedFolder(id: 'rec', label: '~/Movies', ref: 'b', known: {'vieux.mov'}),
  ]);
  final container = ProviderContainer(
    overrides: [
      settingsRepositoryProvider.overrideWithValue(InMemorySettingsRepository(const ApiSettings(baseUrl: 'memory'))),
      sessionRepositoryProvider.overrideWithValue(demoSessionRepository()),
      callsRepositoryProvider.overrideWithValue(calls),
      recordingSourceProvider.overrideWithValue(source),
      watchedFoldersRepositoryProvider.overrideWithValue(store),
      clockProvider.overrideWithValue(() => _now),
    ],
  );
  await bootstrap(container);
  await tester.binding.setSurfaceSize(const Size(1200, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TranscriptionsApp()));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return (container, calls, store);
}

Future<void> _teardown(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox());
  container.dispose();
  await tester.pump();
}

Future<void> _settle(WidgetTester tester) => tester.pumpAndSettle(const Duration(milliseconds: 100));

void main() {
  testWidgets('nouvel enregistrement proposé, importé après confirmation', (tester) async {
    final source = FakeRecordingSource()
      ..put('rec', 'vieux.mov', _now.subtract(const Duration(days: 2)))
      ..put('rec', 'Point équipe.m4a', _now.subtract(const Duration(minutes: 3)));
    final (container, calls, store) = await _pump(tester, source);
    await _settle(tester);

    expect(find.text('Nouvel enregistrement dans ~/Movies'), findsOneWidget);
    expect(find.text('Point équipe.m4a'), findsOneWidget);

    await tester.tap(find.text('Importer…'));
    await _settle(tester);
    await tester.tap(find.text('Envoyer'));
    await _settle(tester);
    await tester.pump(const Duration(seconds: 3)); // fin de l'envoi simulé

    expect(find.text('Nouvel enregistrement dans ~/Movies'), findsNothing);
    expect(store.folders.single.known, {'vieux.mov', 'Point équipe.m4a'});
    expect((await calls.list()).single.originalFilename, 'Point équipe.m4a');
    await _teardown(tester, container);
  });

  testWidgets('ignorer : plus proposé, rien envoyé', (tester) async {
    final source = FakeRecordingSource()
      ..put('rec', 'a.mov', _now.subtract(const Duration(minutes: 3)))
      ..put('rec', 'b.mov', _now.subtract(const Duration(minutes: 2)));
    final (container, calls, store) = await _pump(tester, source);
    await _settle(tester);
    expect(find.text('2 nouveaux enregistrements dans vos dossiers suivis'), findsOneWidget);
    expect(find.text('b.mov · a.mov'), findsOneWidget);

    await tester.tap(find.text('Ignorer'));
    await _settle(tester);
    expect(find.textContaining('nouveaux enregistrements'), findsNothing);
    expect(store.folders.single.known, containsAll(['a.mov', 'b.mov']));
    expect(await calls.list(), isEmpty);
    await _teardown(tester, container);
  });
}
