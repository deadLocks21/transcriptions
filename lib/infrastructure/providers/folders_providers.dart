import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/application/services/folders.service.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';

part 'folders_providers.g.dart';

/// Arborescence des dossiers de rangement ; à invalider après chaque modification.
@Riverpod(retry: retryUntilServerBack)
Future<FolderTree> folderTree(Ref ref) async => FolderTree(await ref.watch(foldersRepositoryProvider).list());
