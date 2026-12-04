import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transcriptions/core/domain/model/watched_folder.dart';
import 'package:transcriptions/infrastructure/providers/watch_providers.dart';
import 'package:transcriptions/infrastructure/watch/watched_folders_store.dart';

import '../support/fake_recording_source.dart';

void main() {
  late FakeRecordingSource source;
  late InMemoryWatchedFolders store;
  late DateTime now;
  late ProviderContainer container;

  FolderWatch watch() => container.read(folderWatchProvider.notifier);
  WatchState state() => container.read(folderWatchProvider).requireValue;
  List<String> pendingNames() => state().pending.map((p) => p.recording.name).toList();

  setUp(() async {
    source = FakeRecordingSource();
    store = InMemoryWatchedFolders();
    now = DateTime(2026, 11, 27, 10);
    container = ProviderContainer(
      overrides: [
        recordingSourceProvider.overrideWithValue(source),
        watchedFoldersRepositoryProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    await container.read(folderWatchProvider.future);
  });

  tearDown(() => container.dispose());

  test('ajout : les fichiers déjà présents sont ignorés, les suivants proposés une fois stables', () async {
    source.put('rec', 'ancien.mov', now.subtract(const Duration(days: 3)));
    source.nextPick = const WatchedFolder(id: 'rec', label: '~/Movies', ref: 'bookmark');
    expect(await watch().addFolder(), isTrue);
    expect(store.folders.single.known, {'ancien.mov'});

    await watch().scan();
    expect(pendingNames(), isEmpty);

    // En cours d'écriture : pas encore proposé.
    source.put('rec', '2026-11-27 10-00-00.mov', now.subtract(const Duration(seconds: 5)));
    source.put('rec', 'notes.txt', now.subtract(const Duration(minutes: 5))); // filtré par la source réelle
    source.files['rec']!.removeWhere((r) => r.name == 'notes.txt');
    await watch().scan();
    expect(pendingNames(), isEmpty);

    now = now.add(const Duration(minutes: 1));
    await watch().scan();
    expect(pendingNames(), ['2026-11-27 10-00-00.mov']);
    final first = state().pending.single;
    await watch().scan();
    expect(identical(state().pending.single, first), isTrue, reason: 'même proposition d’un passage à l’autre');
  });

  test('importé ou ignoré : plus proposé, mémorisé sur l’appareil', () async {
    source.nextPick = const WatchedFolder(id: 'rec', label: 'Enregistrements', ref: 'content://tree');
    await watch().addFolder();
    source.put('rec', 'a.m4a', now.subtract(const Duration(minutes: 2)));
    source.put('rec', 'b.m4a', now.subtract(const Duration(minutes: 1)));
    await watch().scan();
    expect(pendingNames(), ['b.m4a', 'a.m4a']); // le plus récent d'abord

    await watch().markHandled(state().pending.where((p) => p.recording.name == 'a.m4a'));
    expect(pendingNames(), ['b.m4a']);
    expect(store.folders.single.known, {'a.m4a'});
    await watch().scan();
    expect(pendingNames(), ['b.m4a']);
  });

  test('accès perdu : erreur sur le dossier ; retrait : permission rendue, propositions effacées', () async {
    source.nextPick = const WatchedFolder(id: 'rec', label: 'Enregistrements', ref: 'x');
    await watch().addFolder();
    source.put('rec', 'a.m4a', now.subtract(const Duration(minutes: 2)));
    await watch().scan();
    expect(pendingNames(), ['a.m4a']);

    source.broken.add('rec');
    await watch().scan();
    expect(state().errors.keys, ['rec']);
    expect(pendingNames(), isEmpty);

    await watch().removeFolder('rec');
    expect(source.forgotten, ['rec']);
    expect(state().folders, isEmpty);
    expect(store.folders, isEmpty);
  });

  test('sélection annulée : rien n’est ajouté', () async {
    expect(await watch().addFolder(), isFalse);
    expect(state().folders, isEmpty);
  });

  test('fichier d’un envoi incomplet : retrouvé par nom et taille, dossier inaccessible passé', () async {
    source.nextPick = const WatchedFolder(id: 'casse', label: 'Ancien', ref: 'x');
    await watch().addFolder();
    source.nextPick = const WatchedFolder(id: 'rec', label: '~/Movies', ref: 'bookmark');
    await watch().addFolder();
    source.broken.add('casse');
    source.put('rec', 'appel.mov', now, size: 2048);

    final found = await watch().findRecording('appel.mov', 2048);
    expect(found?.folder.label, '~/Movies');
    expect(found?.file.size, 2048);

    expect(await watch().findRecording('appel.mov', 1024), isNull, reason: 'même nom, autre contenu');
    expect(await watch().findRecording('autre.mov', 2048), isNull);
  });
}
