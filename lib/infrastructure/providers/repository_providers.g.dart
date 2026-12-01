// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'repository_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(dio)
final dioProvider = DioProvider._();

final class DioProvider extends $FunctionalProvider<Dio, Dio, Dio>
    with $Provider<Dio> {
  DioProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dioProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dioHash();

  @$internal
  @override
  $ProviderElement<Dio> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Dio create(Ref ref) {
    return dio(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Dio value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Dio>(value),
    );
  }
}

String _$dioHash() => r'7260aa4ef05c9e6b868e8d05f5e2e0d151564191';

/// `memory` → données de démo en mémoire, sinon l'API.

@ProviderFor(callsRepository)
final callsRepositoryProvider = CallsRepositoryProvider._();

/// `memory` → données de démo en mémoire, sinon l'API.

final class CallsRepositoryProvider
    extends
        $FunctionalProvider<CallsRepository, CallsRepository, CallsRepository>
    with $Provider<CallsRepository> {
  /// `memory` → données de démo en mémoire, sinon l'API.
  CallsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'callsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$callsRepositoryHash();

  @$internal
  @override
  $ProviderElement<CallsRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CallsRepository create(Ref ref) {
    return callsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CallsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CallsRepository>(value),
    );
  }
}

String _$callsRepositoryHash() => r'd6e948260d6d9256e5292f4ccb9e6c2dfbc2591e';

@ProviderFor(foldersRepository)
final foldersRepositoryProvider = FoldersRepositoryProvider._();

final class FoldersRepositoryProvider
    extends
        $FunctionalProvider<
          FoldersRepository,
          FoldersRepository,
          FoldersRepository
        >
    with $Provider<FoldersRepository> {
  FoldersRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'foldersRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$foldersRepositoryHash();

  @$internal
  @override
  $ProviderElement<FoldersRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  FoldersRepository create(Ref ref) {
    return foldersRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FoldersRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FoldersRepository>(value),
    );
  }
}

String _$foldersRepositoryHash() => r'c6ea1acdf92cf68f879f056c30e11b15ad8e5956';

@ProviderFor(fileSaver)
final fileSaverProvider = FileSaverProvider._();

final class FileSaverProvider
    extends $FunctionalProvider<FileSaver, FileSaver, FileSaver>
    with $Provider<FileSaver> {
  FileSaverProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'fileSaverProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$fileSaverHash();

  @$internal
  @override
  $ProviderElement<FileSaver> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FileSaver create(Ref ref) {
    return fileSaver(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FileSaver value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FileSaver>(value),
    );
  }
}

String _$fileSaverHash() => r'ff9799393aaaaf18897644ba1fe954b4aff43131';
