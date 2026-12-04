import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/providers/uploads_providers.dart';
import 'package:transcriptions/infrastructure/settings/shared_prefs_settings_repository.dart';

import '../support/demo_session.dart';

class _BytesFile implements MediaFile {
  @override
  final String name;
  final List<int> bytes;
  _BytesFile(this.name, this.bytes);
  @override
  int get size => bytes.length;
  @override
  String get mimeType => 'video/quicktime';
  @override
  Stream<List<int>> openRead() => Stream.fromIterable([bytes.sublist(0, 512), bytes.sublist(512)]);
  @override
  Future<T> withAccess<T>(Future<T> Function() body) => body();
}

void main() {
  test("un envoi pendant que la liste des appels est affichée aboutit (pas de dépendance circulaire)", () async {
    final repo = InMemoryCallsRepository(seed: false, processingDelay: const Duration(milliseconds: 10));
    final container = ProviderContainer(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(InMemorySettingsRepository(const ApiSettings(baseUrl: 'memory'))),
        sessionRepositoryProvider.overrideWithValue(demoSessionRepository()),
        callsRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    await bootstrap(container);

    // Comme l'écran d'accueil : la liste est écoutée pendant l'envoi.
    final sub = container.listen(callsProvider, (_, _) {});
    addTearDown(sub.close);
    await container.read(callsProvider.future);

    final uploads = container.read(uploadsControllerProvider.notifier);
    final done = uploads.start(
      UploadRequest(file: _BytesFile('2026-11-25 20-20-26.mov', List.filled(2048, 7)), source: SourceHint.auto),
    );
    // Pendant l'envoi, la tâche est visible et sans erreur.
    final during = container.read(uploadsControllerProvider);
    expect(during.single.error, isNull);
    await done;

    final calls = await repo.list();
    expect(calls.single.originalFilename, '2026-11-25 20-20-26.mov');
    final tasks = container.read(uploadsControllerProvider);
    expect(tasks.where((t) => t.phase == UploadPhase.failed), isEmpty, reason: tasks.map((t) => t.error).join('\n'));
  });

  group('renvoi du fichier d’un envoi incomplet', () {
    late InMemoryCallsRepository repo;
    late ProviderContainer container;

    setUp(() async {
      repo = InMemoryCallsRepository(seed: false, processingDelay: const Duration(milliseconds: 10));
      container = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(
            InMemorySettingsRepository(const ApiSettings(baseUrl: 'memory')),
          ),
          sessionRepositoryProvider.overrideWithValue(demoSessionRepository()),
          callsRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      await bootstrap(container);
    });

    // Appel déclaré dont le fichier n'est jamais arrivé (envoi coupé).
    Future<Call> incomplete() => repo.create(UploadRequest(file: _BytesFile('appel.mov', List.filled(2048, 7))));

    test('le même fichier relance le traitement', () async {
      final call = await incomplete();
      await container
          .read(uploadsControllerProvider.notifier)
          .resend(call, _BytesFile('appel.mov', List.filled(2048, 7)));

      expect((await repo.get(call.id)).status, isNot(CallStatus.awaitingUpload));
      final tasks = container.read(uploadsControllerProvider);
      expect(tasks.where((t) => t.phase == UploadPhase.failed), isEmpty, reason: tasks.map((t) => t.error).join('\n'));
    });

    test('un fichier d’une autre taille est refusé sans rien envoyer', () async {
      final call = await incomplete();
      await container
          .read(uploadsControllerProvider.notifier)
          .resend(call, _BytesFile('autre.mov', List.filled(1024, 7)));

      expect((await repo.get(call.id)).status, CallStatus.awaitingUpload);
      final task = container.read(uploadsControllerProvider).single;
      expect(task.phase, UploadPhase.failed);
      expect(task.callId, call.id);
      expect(task.error, contains('ne correspond pas'));
    });
  });
}
