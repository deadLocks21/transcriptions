// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playback_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(playbackProgressRepository)
final playbackProgressRepositoryProvider =
    PlaybackProgressRepositoryProvider._();

final class PlaybackProgressRepositoryProvider
    extends
        $FunctionalProvider<
          PlaybackProgressRepository,
          PlaybackProgressRepository,
          PlaybackProgressRepository
        >
    with $Provider<PlaybackProgressRepository> {
  PlaybackProgressRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playbackProgressRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playbackProgressRepositoryHash();

  @$internal
  @override
  $ProviderElement<PlaybackProgressRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PlaybackProgressRepository create(Ref ref) {
    return playbackProgressRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlaybackProgressRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlaybackProgressRepository>(value),
    );
  }
}

String _$playbackProgressRepositoryHash() =>
    r'43033ae16e67dbf996825cdeaf38288b162e8e45';

/// Positions de lecture par appel (reprise, barre de progression de l'accueil).

@ProviderFor(PlaybackProgresses)
final playbackProgressesProvider = PlaybackProgressesProvider._();

/// Positions de lecture par appel (reprise, barre de progression de l'accueil).
final class PlaybackProgressesProvider
    extends
        $AsyncNotifierProvider<
          PlaybackProgresses,
          Map<String, PlaybackProgress>
        > {
  /// Positions de lecture par appel (reprise, barre de progression de l'accueil).
  PlaybackProgressesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playbackProgressesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playbackProgressesHash();

  @$internal
  @override
  PlaybackProgresses create() => PlaybackProgresses();
}

String _$playbackProgressesHash() =>
    r'5266f2e03978ca9b93f24fe8ba371bd91246f4da';

/// Positions de lecture par appel (reprise, barre de progression de l'accueil).

abstract class _$PlaybackProgresses
    extends $AsyncNotifier<Map<String, PlaybackProgress>> {
  FutureOr<Map<String, PlaybackProgress>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<Map<String, PlaybackProgress>>,
              Map<String, PlaybackProgress>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<Map<String, PlaybackProgress>>,
                Map<String, PlaybackProgress>
              >,
              AsyncValue<Map<String, PlaybackProgress>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
