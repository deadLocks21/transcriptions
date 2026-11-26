// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'transcript_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Transcription d'un appel et ses corrections (texte, voix, suppression).

@ProviderFor(CallTranscriptController)
final callTranscriptControllerProvider = CallTranscriptControllerFamily._();

/// Transcription d'un appel et ses corrections (texte, voix, suppression).
final class CallTranscriptControllerProvider
    extends $AsyncNotifierProvider<CallTranscriptController, CallTranscript> {
  /// Transcription d'un appel et ses corrections (texte, voix, suppression).
  CallTranscriptControllerProvider._({
    required CallTranscriptControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: retryUntilServerBack,
         name: r'callTranscriptControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$callTranscriptControllerHash();

  @override
  String toString() {
    return r'callTranscriptControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  CallTranscriptController create() => CallTranscriptController();

  @override
  bool operator ==(Object other) {
    return other is CallTranscriptControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$callTranscriptControllerHash() =>
    r'33d39f456ee526d68da8b578946918216d91c25a';

/// Transcription d'un appel et ses corrections (texte, voix, suppression).

final class CallTranscriptControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          CallTranscriptController,
          AsyncValue<CallTranscript>,
          CallTranscript,
          FutureOr<CallTranscript>,
          String
        > {
  CallTranscriptControllerFamily._()
    : super(
        retry: retryUntilServerBack,
        name: r'callTranscriptControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Transcription d'un appel et ses corrections (texte, voix, suppression).

  CallTranscriptControllerProvider call(String callId) =>
      CallTranscriptControllerProvider._(argument: callId, from: this);

  @override
  String toString() => r'callTranscriptControllerProvider';
}

/// Transcription d'un appel et ses corrections (texte, voix, suppression).

abstract class _$CallTranscriptController
    extends $AsyncNotifier<CallTranscript> {
  late final _$args = ref.$arg as String;
  String get callId => _$args;

  FutureOr<CallTranscript> build(String callId);
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<CallTranscript>, CallTranscript>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<CallTranscript>, CallTranscript>,
              AsyncValue<CallTranscript>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, () => build(_$args));
  }
}
