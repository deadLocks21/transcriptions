import 'package:flutter_test/flutter_test.dart';
import 'package:transcriptions/core/application/services/folders.service.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/folder.dart';

Call _call(String id, List<String> folderIds) => Call(
  id: id,
  title: id,
  originalFilename: '$id.m4a',
  contentType: 'audio/mp4',
  sizeBytes: 1,
  mediaKind: MediaKind.audio,
  sourceHint: SourceHint.auto,
  participants: const [],
  folderIds: folderIds,
  recordedAt: null,
  status: CallStatus.done,
  currentStep: null,
  pipeline: Pipeline.standard,
  steps: const {},
  error: null,
  durationSeconds: null,
  kdriveFolderPath: null,
  kdriveUrl: null,
  dovetailProjectId: null,
  dovetailUrl: null,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  final tree = FolderTree(const [
    Folder(id: 'kick', name: 'Kick-off', parentId: 'acme'),
    Folder(id: 'clients', name: 'Clients'),
    Folder(id: 'acme', name: 'Acme', parentId: 'clients'),
    Folder(id: 'equipe', name: 'Équipe'),
    Folder(id: 'beta', name: 'beta', parentId: 'clients'),
    Folder(id: 'orphan', name: 'Orphelin', parentId: 'supprimé'),
  ]);

  test('arbre trié sans casse ni accents ; parent inconnu → racine', () {
    expect(tree.roots.map((f) => f.id), ['clients', 'equipe', 'orphan']);
    expect(tree.flatten().map((e) => '${'  ' * e.$2}${e.$1.name}'), [
      'Clients',
      '  Acme',
      '    Kick-off',
      '  beta',
      'Équipe',
      'Orphelin',
    ]);
  });

  test('chemins, descendants et cibles de déplacement', () {
    expect(tree.pathLabel('kick'), 'Clients / Acme / Kick-off');
    expect(tree.selfAndDescendants('clients'), {'clients', 'acme', 'kick', 'beta'});
    expect(tree.flatten(excludeSubtreeOf: 'acme').map((e) => e.$1.id), ['clients', 'beta', 'equipe', 'orphan']);
  });

  test('appartenance avec sous-dossiers, comptage, dossiers supprimés ignorés', () {
    final calls = [
      _call('a', ['kick']),
      _call('b', ['acme', 'beta']),
      _call('c', ['equipe', 'disparu']),
      _call('d', ['disparu']),
    ];
    expect(tree.contains('clients', calls[0]), isTrue);
    expect(tree.contains('beta', calls[0]), isFalse);
    expect(tree.callCount('clients', calls), 2, reason: 'b compté une fois malgré deux dossiers');
    expect(tree.resolve(calls[2].folderIds).map((f) => f.id), ['equipe']);
    expect(tree.resolve(calls[3].folderIds), isEmpty);
    expect(tree.namesOf(calls[1]), ['Acme', 'beta']);
  });

  test('nom nettoyé et clé d’unicité', () {
    expect(cleanFolderName('  Clients   2026 '), 'Clients 2026');
    expect(folderKey('Équipe  Produit'), folderKey('equipe produit'));
  });

  test('libellé compact : partie commune écrite une fois par dossier racine', () {
    final tree = FolderTree(const [
      Folder(id: 'lcf', name: 'Le Coteau Fleuri'),
      Folder(id: 'coord', name: 'Coordination', parentId: 'lcf'),
      Folder(id: 'ses', name: 'SES', parentId: 'coord'),
      Folder(id: 'sej', name: 'Séjours', parentId: 'lcf'),
      Folder(id: 'hiver', name: 'Camp d’hiver', parentId: 'sej'),
      Folder(id: 'printemps', name: 'Camp de printemps', parentId: 'sej'),
      Folder(id: 'equipe', name: 'Équipe'),
    ]);
    expect(tree.summaryLabel(['ses']), 'Le Coteau Fleuri / Coordination / SES');
    expect(
      tree.summaryLabel(['printemps', 'ses']),
      'Le Coteau Fleuri : Coordination / SES, Séjours / Camp de printemps',
    );
    expect(tree.summaryLabel(['hiver', 'printemps']), 'Le Coteau Fleuri / Séjours : Camp de printemps, Camp d’hiver');
    // Un dossier et son sous-dossier : chacun garde son nom.
    expect(tree.summaryLabel(['sej', 'printemps']), 'Le Coteau Fleuri : Séjours, Séjours / Camp de printemps');
    // Racine elle-même cochée : pas de partie commune possible.
    expect(tree.summaryLabel(['lcf', 'ses']), 'Le Coteau Fleuri · Le Coteau Fleuri / Coordination / SES');
    expect(tree.summaryLabel(['equipe', 'hiver', 'inconnu']), 'Équipe · Le Coteau Fleuri / Séjours / Camp d’hiver');
    expect(tree.summaryLabel(const []), '');
  });

  test('archivage hérité des parents ; appel archivé seulement si tous ses dossiers le sont', () {
    final tree = FolderTree(const [
      Folder(id: 'old', name: '2025', archived: true),
      Folder(id: 'camp', name: 'Camp', parentId: 'old'),
      Folder(id: 'team', name: 'Équipe'),
    ]);
    expect(tree.isArchived('old'), isTrue);
    expect(tree.isArchived('camp'), isTrue);
    expect(tree.isArchived('team'), isFalse);
    expect(tree.isCallArchived(_call('a', ['camp'])), isTrue);
    expect(tree.isCallArchived(_call('b', ['camp', 'team'])), isFalse);
    expect(tree.isCallArchived(_call('c', [])), isFalse); // non rangé : visible
    expect(tree.isCallArchived(_call('d', ['supprime'])), isFalse);
  });
}
