// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'watch_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(recordingSource)
final recordingSourceProvider = RecordingSourceProvider._();

final class RecordingSourceProvider
    extends
        $FunctionalProvider<RecordingSource, RecordingSource, RecordingSource>
    with $Provider<RecordingSource> {
  RecordingSourceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recordingSourceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recordingSourceHash();

  @$internal
  @override
  $ProviderElement<RecordingSource> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  RecordingSource create(Ref ref) {
    return recordingSource(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RecordingSource value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RecordingSource>(value),
    );
  }
}

String _$recordingSourceHash() => r'58d5ced931f0118db6d30ca30936aefe0b604299';

@ProviderFor(watchedFoldersRepository)
final watchedFoldersRepositoryProvider = WatchedFoldersRepositoryProvider._();

final class WatchedFoldersRepositoryProvider
    extends
        $FunctionalProvider<
          WatchedFoldersRepository,
          WatchedFoldersRepository,
          WatchedFoldersRepository
        >
    with $Provider<WatchedFoldersRepository> {
  WatchedFoldersRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'watchedFoldersRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$watchedFoldersRepositoryHash();

  @$internal
  @override
  $ProviderElement<WatchedFoldersRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  WatchedFoldersRepository create(Ref ref) {
    return watchedFoldersRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(WatchedFoldersRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<WatchedFoldersRepository>(value),
    );
  }
}

String _$watchedFoldersRepositoryHash() =>
    r'19c4d74563c91d68c191589ace87daaa7503427d';

/// Horloge (remplacée dans les tests).

@ProviderFor(clock)
final clockProvider = ClockProvider._();

/// Horloge (remplacée dans les tests).

final class ClockProvider
    extends
        $FunctionalProvider<
          DateTime Function(),
          DateTime Function(),
          DateTime Function()
        >
    with $Provider<DateTime Function()> {
  /// Horloge (remplacée dans les tests).
  ClockProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'clockProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$clockHash();

  @$internal
  @override
  $ProviderElement<DateTime Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DateTime Function() create(Ref ref) {
    return clock(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime Function()>(value),
    );
  }
}

String _$clockHash() => r'3f65ad34ac6fcd532de9004042bdf2ed2bd85b13';

/// Suivi des dossiers : passage au démarrage, toutes les minutes et au retour
/// au premier plan ; les nouveaux fichiers sont proposés, jamais envoyés seuls.

@ProviderFor(FolderWatch)
final folderWatchProvider = FolderWatchProvider._();

/// Suivi des dossiers : passage au démarrage, toutes les minutes et au retour
/// au premier plan ; les nouveaux fichiers sont proposés, jamais envoyés seuls.
final class FolderWatchProvider
    extends $AsyncNotifierProvider<FolderWatch, WatchState> {
  /// Suivi des dossiers : passage au démarrage, toutes les minutes et au retour
  /// au premier plan ; les nouveaux fichiers sont proposés, jamais envoyés seuls.
  FolderWatchProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'folderWatchProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$folderWatchHash();

  @$internal
  @override
  FolderWatch create() => FolderWatch();
}

String _$folderWatchHash() => r'ddf5b985fa94b1c23af724af9282a9469e024859';

/// Suivi des dossiers : passage au démarrage, toutes les minutes et au retour
/// au premier plan ; les nouveaux fichiers sont proposés, jamais envoyés seuls.

abstract class _$FolderWatch extends $AsyncNotifier<WatchState> {
  FutureOr<WatchState> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<WatchState>, WatchState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<WatchState>, WatchState>,
              AsyncValue<WatchState>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
