// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'assistant_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(assistantRepository)
final assistantRepositoryProvider = AssistantRepositoryProvider._();

final class AssistantRepositoryProvider
    extends
        $FunctionalProvider<
          AssistantRepository,
          AssistantRepository,
          AssistantRepository
        >
    with $Provider<AssistantRepository> {
  AssistantRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'assistantRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$assistantRepositoryHash();

  @$internal
  @override
  $ProviderElement<AssistantRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AssistantRepository create(Ref ref) {
    return assistantRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AssistantRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AssistantRepository>(value),
    );
  }
}

String _$assistantRepositoryHash() =>
    r'f5099114af4d54d7352f7112504cd9438bcf3124';

/// Conversation avec l'assistant, gardée tant que l'app est ouverte (rien n'est
/// enregistré, ni sur l'appareil ni sur le serveur) et vidée au changement de compte.

@ProviderFor(AssistantChat)
final assistantChatProvider = AssistantChatProvider._();

/// Conversation avec l'assistant, gardée tant que l'app est ouverte (rien n'est
/// enregistré, ni sur l'appareil ni sur le serveur) et vidée au changement de compte.
final class AssistantChatProvider
    extends $NotifierProvider<AssistantChat, AssistantChatState> {
  /// Conversation avec l'assistant, gardée tant que l'app est ouverte (rien n'est
  /// enregistré, ni sur l'appareil ni sur le serveur) et vidée au changement de compte.
  AssistantChatProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'assistantChatProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$assistantChatHash();

  @$internal
  @override
  AssistantChat create() => AssistantChat();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AssistantChatState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AssistantChatState>(value),
    );
  }
}

String _$assistantChatHash() => r'633cff6fa48ee55ff840b16c20f57c1abd83d9ed';

/// Conversation avec l'assistant, gardée tant que l'app est ouverte (rien n'est
/// enregistré, ni sur l'appareil ni sur le serveur) et vidée au changement de compte.

abstract class _$AssistantChat extends $Notifier<AssistantChatState> {
  AssistantChatState build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AssistantChatState, AssistantChatState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AssistantChatState, AssistantChatState>,
              AssistantChatState,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
