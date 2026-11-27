// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settings_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(settingsRepository)
final settingsRepositoryProvider = SettingsRepositoryProvider._();

final class SettingsRepositoryProvider
    extends
        $FunctionalProvider<
          SettingsRepository,
          SettingsRepository,
          SettingsRepository
        >
    with $Provider<SettingsRepository> {
  SettingsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'settingsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$settingsRepositoryHash();

  @$internal
  @override
  $ProviderElement<SettingsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SettingsRepository create(Ref ref) {
    return settingsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SettingsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SettingsRepository>(value),
    );
  }
}

String _$settingsRepositoryHash() =>
    r'8d6f3a5d2c84e3bc88ac13b11c6144e3d749284d';

@ProviderFor(ApiSettingsController)
final apiSettingsControllerProvider = ApiSettingsControllerProvider._();

final class ApiSettingsControllerProvider
    extends $AsyncNotifierProvider<ApiSettingsController, ApiSettings> {
  ApiSettingsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'apiSettingsControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$apiSettingsControllerHash();

  @$internal
  @override
  ApiSettingsController create() => ApiSettingsController();
}

String _$apiSettingsControllerHash() =>
    r'fa064689179c17e617b2d2ad336df440cb6f45f1';

abstract class _$ApiSettingsController extends $AsyncNotifier<ApiSettings> {
  FutureOr<ApiSettings> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<ApiSettings>, ApiSettings>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<ApiSettings>, ApiSettings>,
              AsyncValue<ApiSettings>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
