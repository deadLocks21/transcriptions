// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'calls_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Liste des appels, du plus récent au plus ancien (date d'enregistrement), rafraîchie toutes les 2 s tant qu'un appel est en cours
/// (un envoi en cours compte : l'appel est déjà déclaré, `awaitingUpload`).
///
/// Ne surveille PAS la file d'uploads : c'est elle qui invalide cette liste à
/// la création et à la fin d'un envoi, et Riverpod refuse qu'un provider
/// invalide un provider qui dépend de lui (`CircularDependencyError`).

@ProviderFor(calls)
final callsProvider = CallsProvider._();

/// Liste des appels, du plus récent au plus ancien (date d'enregistrement), rafraîchie toutes les 2 s tant qu'un appel est en cours
/// (un envoi en cours compte : l'appel est déjà déclaré, `awaitingUpload`).
///
/// Ne surveille PAS la file d'uploads : c'est elle qui invalide cette liste à
/// la création et à la fin d'un envoi, et Riverpod refuse qu'un provider
/// invalide un provider qui dépend de lui (`CircularDependencyError`).

final class CallsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Call>>,
          List<Call>,
          FutureOr<List<Call>>
        >
    with $FutureModifier<List<Call>>, $FutureProvider<List<Call>> {
  /// Liste des appels, du plus récent au plus ancien (date d'enregistrement), rafraîchie toutes les 2 s tant qu'un appel est en cours
  /// (un envoi en cours compte : l'appel est déjà déclaré, `awaitingUpload`).
  ///
  /// Ne surveille PAS la file d'uploads : c'est elle qui invalide cette liste à
  /// la création et à la fin d'un envoi, et Riverpod refuse qu'un provider
  /// invalide un provider qui dépend de lui (`CircularDependencyError`).
  CallsProvider._()
    : super(
        from: null,
        argument: null,
        retry: retryUntilServerBack,
        name: r'callsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$callsHash();

  @$internal
  @override
  $FutureProviderElement<List<Call>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Call>> create(Ref ref) {
    return calls(ref);
  }
}

String _$callsHash() => r'e8fed8bcd5f6d8a91645ee74ac49282725e4194b';

/// Détail d'un appel : suivi rapproché pendant le traitement et l'écriture de
/// transcription.md sur kDrive, plus espacé tant que Dovetail transcrit.

@ProviderFor(callDetail)
final callDetailProvider = CallDetailFamily._();

/// Détail d'un appel : suivi rapproché pendant le traitement et l'écriture de
/// transcription.md sur kDrive, plus espacé tant que Dovetail transcrit.

final class CallDetailProvider
    extends $FunctionalProvider<AsyncValue<Call>, Call, FutureOr<Call>>
    with $FutureModifier<Call>, $FutureProvider<Call> {
  /// Détail d'un appel : suivi rapproché pendant le traitement et l'écriture de
  /// transcription.md sur kDrive, plus espacé tant que Dovetail transcrit.
  CallDetailProvider._({
    required CallDetailFamily super.from,
    required String super.argument,
  }) : super(
         retry: retryUntilServerBack,
         name: r'callDetailProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$callDetailHash();

  @override
  String toString() {
    return r'callDetailProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Call> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Call> create(Ref ref) {
    final argument = this.argument as String;
    return callDetail(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is CallDetailProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$callDetailHash() => r'c0c3991564574a06a4321d9865f5f2479b663d9c';

/// Détail d'un appel : suivi rapproché pendant le traitement et l'écriture de
/// transcription.md sur kDrive, plus espacé tant que Dovetail transcrit.

final class CallDetailFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Call>, String> {
  CallDetailFamily._()
    : super(
        retry: retryUntilServerBack,
        name: r'callDetailProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Détail d'un appel : suivi rapproché pendant le traitement et l'écriture de
  /// transcription.md sur kDrive, plus espacé tant que Dovetail transcrit.

  CallDetailProvider call(String id) =>
      CallDetailProvider._(argument: id, from: this);

  @override
  String toString() => r'callDetailProvider';
}

@ProviderFor(serverInfo)
final serverInfoProvider = ServerInfoProvider._();

final class ServerInfoProvider
    extends
        $FunctionalProvider<
          AsyncValue<ServerInfo>,
          ServerInfo,
          FutureOr<ServerInfo>
        >
    with $FutureModifier<ServerInfo>, $FutureProvider<ServerInfo> {
  ServerInfoProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'serverInfoProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$serverInfoHash();

  @$internal
  @override
  $FutureProviderElement<ServerInfo> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<ServerInfo> create(Ref ref) {
    return serverInfo(ref);
  }
}

String _$serverInfoHash() => r'4be7ce0e725ba7b59dfe57871362c70522d718bd';

@ProviderFor(serverModels)
final serverModelsProvider = ServerModelsProvider._();

final class ServerModelsProvider
    extends
        $FunctionalProvider<
          AsyncValue<ServerModels>,
          ServerModels,
          FutureOr<ServerModels>
        >
    with $FutureModifier<ServerModels>, $FutureProvider<ServerModels> {
  ServerModelsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'serverModelsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$serverModelsHash();

  @$internal
  @override
  $FutureProviderElement<ServerModels> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ServerModels> create(Ref ref) {
    return serverModels(ref);
  }
}

String _$serverModelsHash() => r'a12b1db70fc3a1e64dbfcf900f8a9796f9c9a212';

@ProviderFor(dovetailProjects)
final dovetailProjectsProvider = DovetailProjectsProvider._();

final class DovetailProjectsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DovetailProject>>,
          List<DovetailProject>,
          FutureOr<List<DovetailProject>>
        >
    with
        $FutureModifier<List<DovetailProject>>,
        $FutureProvider<List<DovetailProject>> {
  DovetailProjectsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dovetailProjectsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dovetailProjectsHash();

  @$internal
  @override
  $FutureProviderElement<List<DovetailProject>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<DovetailProject>> create(Ref ref) {
    return dovetailProjects(ref);
  }
}

String _$dovetailProjectsHash() => r'f919d3ce09a7b7425f1f20732cd838f486229496';
