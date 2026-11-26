import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/ui/pages/home/upload_dialog.widget.dart';

class _File implements MediaFile {
  @override
  String get name => '2026-11-25 20-20-26.mov';
  @override
  int get size => 5421791144;
  @override
  String get mimeType => 'video/quicktime';
  @override
  Stream<List<int>> openRead() => const Stream.empty();
  @override
  Future<T> withAccess<T>(Future<T> Function() body) => body();
}

/// Serveur sans DOVETAIL_PROJECT_ID (cas réel du premier test).
class _NoDefaultRepo extends InMemoryCallsRepository {
  _NoDefaultRepo() : super(seed: false);
  @override
  Future<ServerInfo> serverInfo() async => const ServerInfo(
        fakeIntegrations: false,
        meetDiarization: false,
        defaultProjectId: null,
        maxUploadBytes: 10737418240,
        visionModel: 'x',
      );
}

Future<List<UploadRequest>?> _submitUntouched(WidgetTester tester, InMemoryCallsRepository repo) async {
  List<UploadRequest>? result;
  await tester.pumpWidget(ProviderScope(
    overrides: [callsRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await UploadDialog.show(context, [_File()]),
          child: const Text('ouvrir'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('ouvrir'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Envoyer'));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  testWidgets('sans projet par défaut côté serveur, le premier projet affiché est envoyé', (tester) async {
    final requests = await _submitUntouched(tester, _NoDefaultRepo());
    expect(requests!.single.dovetailProjectId, 'demo-project');
  });

  testWidgets('avec un projet par défaut, celui-ci est envoyé sans toucher la liste', (tester) async {
    final repo = InMemoryCallsRepository(seed: false);
    final requests = await _submitUntouched(tester, repo);
    expect(requests!.single.dovetailProjectId, (await repo.serverInfo()).defaultProjectId);
  });
}
