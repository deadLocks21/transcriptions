// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'call_player.controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Fabrique du moteur de lecture (remplacée dans les tests).

@ProviderFor(playerEngineFactory)
final playerEngineFactoryProvider = PlayerEngineFactoryProvider._();

/// Fabrique du moteur de lecture (remplacée dans les tests).

final class PlayerEngineFactoryProvider
    extends
        $FunctionalProvider<
          PlayerEngine Function(),
          PlayerEngine Function(),
          PlayerEngine Function()
        >
    with $Provider<PlayerEngine Function()> {
  /// Fabrique du moteur de lecture (remplacée dans les tests).
  PlayerEngineFactoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playerEngineFactoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playerEngineFactoryHash();

  @$internal
  @override
  $ProviderElement<PlayerEngine Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PlayerEngine Function() create(Ref ref) {
    return playerEngineFactory(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlayerEngine Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlayerEngine Function()>(value),
    );
  }
}

String _$playerEngineFactoryHash() =>
    r'747691daf0e76b35d9ecd3d8712ffe35652d3254';

/// Flux de l'enregistrement (`GET /calls/:id/media`) avec les en-têtes de session ;
/// null en mode démo (pas de serveur).

@ProviderFor(callMediaSource)
final callMediaSourceProvider = CallMediaSourceFamily._();

/// Flux de l'enregistrement (`GET /calls/:id/media`) avec les en-têtes de session ;
/// null en mode démo (pas de serveur).

final class CallMediaSourceProvider
    extends $FunctionalProvider<MediaSource?, MediaSource?, MediaSource?>
    with $Provider<MediaSource?> {
  /// Flux de l'enregistrement (`GET /calls/:id/media`) avec les en-têtes de session ;
  /// null en mode démo (pas de serveur).
  CallMediaSourceProvider._({
    required CallMediaSourceFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'callMediaSourceProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$callMediaSourceHash();

  @override
  String toString() {
    return r'callMediaSourceProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<MediaSource?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  MediaSource? create(Ref ref) {
    final argument = this.argument as String;
    return callMediaSource(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MediaSource? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MediaSource?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CallMediaSourceProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$callMediaSourceHash() => r'006e70b1c1b36f7fd7ced600af026c84d1794c4e';

/// Flux de l'enregistrement (`GET /calls/:id/media`) avec les en-têtes de session ;
/// null en mode démo (pas de serveur).

final class CallMediaSourceFamily extends $Family
    with $FunctionalFamilyOverride<MediaSource?, String> {
  CallMediaSourceFamily._()
    : super(
        retry: null,
        name: r'callMediaSourceProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Flux de l'enregistrement (`GET /calls/:id/media`) avec les en-têtes de session ;
  /// null en mode démo (pas de serveur).

  CallMediaSourceProvider call(String callId) =>
      CallMediaSourceProvider._(argument: callId, from: this);

  @override
  String toString() => r'callMediaSourceProvider';
}

/// Lecteur d'un appel, partagé par le lecteur et la transcription (clic sur un
/// horodatage → lecture à cet instant). Le flux n'est ouvert qu'à la première
/// lecture : rien n'est chargé tant qu'on n'écoute pas.

@ProviderFor(CallPlayer)
final callPlayerProvider = CallPlayerFamily._();

/// Lecteur d'un appel, partagé par le lecteur et la transcription (clic sur un
/// horodatage → lecture à cet instant). Le flux n'est ouvert qu'à la première
/// lecture : rien n'est chargé tant qu'on n'écoute pas.
final class CallPlayerProvider
    extends $NotifierProvider<CallPlayer, CallPlayerState> {
  /// Lecteur d'un appel, partagé par le lecteur et la transcription (clic sur un
  /// horodatage → lecture à cet instant). Le flux n'est ouvert qu'à la première
  /// lecture : rien n'est chargé tant qu'on n'écoute pas.
  CallPlayerProvider._({
    required CallPlayerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'callPlayerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$callPlayerHash();

  @override
  String toString() {
    return r'callPlayerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  CallPlayer create() => CallPlayer();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CallPlayerState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CallPlayerState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CallPlayerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$callPlayerHash() => r'a883e418abd902aea709271190dab7e69b7c5598';

/// Lecteur d'un appel, partagé par le lecteur et la transcription (clic sur un
/// horodatage → lecture à cet instant). Le flux n'est ouvert qu'à la première
/// lecture : rien n'est chargé tant qu'on n'écoute pas.

final class CallPlayerFamily extends $Family
    with
        $ClassFamilyOverride<
          CallPlayer,
          CallPlayerState,
          CallPlayerState,
          CallPlayerState,
          String
        > {
  CallPlayerFamily._()
    : super(
        retry: null,
        name: r'callPlayerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Lecteur d'un appel, partagé par le lecteur et la transcription (clic sur un
  /// horodatage → lecture à cet instant). Le flux n'est ouvert qu'à la première
  /// lecture : rien n'est chargé tant qu'on n'écoute pas.

  CallPlayerProvider call(String callId) =>
      CallPlayerProvider._(argument: callId, from: this);

  @override
  String toString() => r'callPlayerProvider';
}

/// Lecteur d'un appel, partagé par le lecteur et la transcription (clic sur un
/// horodatage → lecture à cet instant). Le flux n'est ouvert qu'à la première
/// lecture : rien n'est chargé tant qu'on n'écoute pas.

abstract class _$CallPlayer extends $Notifier<CallPlayerState> {
  late final _$args = ref.$arg as String;
  String get callId => _$args;

  CallPlayerState build(String callId);
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<CallPlayerState, CallPlayerState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CallPlayerState, CallPlayerState>,
              CallPlayerState,
              Object?,
              Object?
            >;
    element.handleCreate(ref, () => build(_$args));
  }
}
