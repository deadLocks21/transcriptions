import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';

/// Serveur qu'on peut couper puis relancer.
class _FlakyRepository extends InMemoryCallsRepository {
  bool offline = false;

  static const _down = ApiException('network_error', message: 'Serveur injoignable');

  @override
  Future<List<Call>> list() => offline ? Future.error(_down) : super.list();

  @override
  Future<Call> get(String id) => offline ? Future.error(_down) : super.get(id);
}

class _EmptyVideo implements MediaFile {
  @override
  String get name => 'appel.mov';
  @override
  int get size => 0;
  @override
  String get mimeType => 'video/quicktime';
  @override
  Stream<List<int>> openRead() => const Stream.empty();
  @override
  Future<T> withAccess<T>(Future<T> Function() body) => body();
}

/// Écoute [provider], coupe le serveur longtemps (bien au-delà des 10 essais
/// par défaut de Riverpod), le relance, et renvoie l'état quelques secondes après.
AsyncValue<T> _afterLongOutage<T>(
  ProviderListenable<AsyncValue<T>> provider, {
  void Function(_FlakyRepository repo)? arrange,
}) {
  late AsyncValue<T> during;
  late AsyncValue<T> after;
  fakeAsync((async) {
    final repo = _FlakyRepository();
    arrange?.call(repo);
    async.flushMicrotasks();
    final container = ProviderContainer(overrides: [callsRepositoryProvider.overrideWithValue(repo)]);
    final sub = container.listen<AsyncValue<T>>(provider, (_, _) {});
    async.flushMicrotasks();
    expect(sub.read().hasValue, isTrue, reason: 'premier chargement');

    repo.offline = true;
    async.elapse(const Duration(minutes: 10));
    during = sub.read();

    repo.offline = false;
    async.elapse(const Duration(seconds: 10));
    after = sub.read();

    sub.close();
    container.dispose();
  });
  expect(during.hasError, isTrue, reason: 'la coupure est visible');
  return after;
}

void main() {
  test('la liste des appels se recharge seule quand le serveur revient', () {
    final state = _afterLongOutage(callsProvider);
    expect(state.hasError, isFalse, reason: '${state.error}');
    expect(state.value, isNotEmpty);
  });

  test("le détail d'un appel en cours se recharge seul quand le serveur revient", () {
    // Appel déclaré, fichier pas encore reçu : le détail se rafraîchit en continu.
    final state = _afterLongOutage(
      callDetailProvider('mem-1'),
      arrange: (repo) => repo.create(UploadRequest(file: _EmptyVideo())),
    );
    expect(state.hasError, isFalse, reason: '${state.error}');
    expect(state.value?.id, 'mem-1');
  });

  test('pas de nouvel essai sur une erreur client : jeton refusé, appel supprimé', () {
    expect(retryUntilServerBack(0, const ApiException('unauthorized', status: 401)), isNull);
    expect(retryUntilServerBack(0, const ApiException('not_found', status: 404)), isNull);
    expect(retryUntilServerBack(0, const ApiException('http_503', status: 503)), isNotNull);
    expect(retryUntilServerBack(0, const ApiException('http_429', status: 429)), isNotNull);
    expect(retryUntilServerBack(1000, const ApiException('network_error')), const Duration(seconds: 5));
    expect(retryUntilServerBack(0, StateError('bug')), isNull);
  });
}
