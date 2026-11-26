// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'folders_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Arborescence des dossiers de rangement ; à invalider après chaque modification.

@ProviderFor(folderTree)
final folderTreeProvider = FolderTreeProvider._();

/// Arborescence des dossiers de rangement ; à invalider après chaque modification.

final class FolderTreeProvider
    extends
        $FunctionalProvider<
          AsyncValue<FolderTree>,
          FolderTree,
          FutureOr<FolderTree>
        >
    with $FutureModifier<FolderTree>, $FutureProvider<FolderTree> {
  /// Arborescence des dossiers de rangement ; à invalider après chaque modification.
  FolderTreeProvider._()
    : super(
        from: null,
        argument: null,
        retry: retryUntilServerBack,
        name: r'folderTreeProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$folderTreeHash();

  @$internal
  @override
  $FutureProviderElement<FolderTree> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<FolderTree> create(Ref ref) {
    return folderTree(ref);
  }
}

String _$folderTreeHash() => r'816b7a3401bb5e378c8b5e18b888d872a34e21a6';
