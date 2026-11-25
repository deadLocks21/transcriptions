// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'uploads_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Envois en cours (barres de progression de l'écran d'accueil).

@ProviderFor(UploadsController)
final uploadsControllerProvider = UploadsControllerProvider._();

/// Envois en cours (barres de progression de l'écran d'accueil).
final class UploadsControllerProvider
    extends $NotifierProvider<UploadsController, List<UploadTask>> {
  /// Envois en cours (barres de progression de l'écran d'accueil).
  UploadsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'uploadsControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$uploadsControllerHash();

  @$internal
  @override
  UploadsController create() => UploadsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<UploadTask> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<UploadTask>>(value),
    );
  }
}

String _$uploadsControllerHash() => r'f032be6acf4a3a431efde14423469cddc68b8af4';

/// Envois en cours (barres de progression de l'écran d'accueil).

abstract class _$UploadsController extends $Notifier<List<UploadTask>> {
  List<UploadTask> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<List<UploadTask>, List<UploadTask>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<List<UploadTask>, List<UploadTask>>,
              List<UploadTask>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
