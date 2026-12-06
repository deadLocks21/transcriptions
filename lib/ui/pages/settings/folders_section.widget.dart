import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/application/services/folders.service.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/folder.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/folders_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/widgets/folder_dialogs.widget.dart';
import 'package:transcriptions/ui/widgets/share_folder_dialog.widget.dart';

enum _FolderAction { addChild, rename, move, share, archive, delete, leave }

/// Gestion de l'arborescence de rangement (réglages) : créer, imbriquer,
/// renommer, déplacer, partager, archiver, supprimer. Rien n'est reflété sur
/// kDrive. Un dossier partagé avec le compte est en lecture seule : on peut
/// seulement le quitter.
class FoldersSection extends ConsumerWidget {
  const FoldersSection({super.key});

  void _refresh(WidgetRef ref) {
    ref.invalidate(folderTreeProvider);
    ref.invalidate(callsProvider);
  }

  Future<void> _create(BuildContext context, WidgetRef ref, {Folder? parent}) async {
    final repo = ref.read(foldersRepositoryProvider);
    final created = await showFolderNameDialog(
      context,
      title: parent == null ? 'Nouveau dossier' : 'Nouveau sous-dossier',
      action: 'Créer',
      hint: parent == null ? 'À la racine' : 'Dans « ${parent.name} »',
      onSubmit: (name) => repo.create(name, parentId: parent?.id),
    );
    if (created) _refresh(ref);
  }

  Future<void> _onAction(
    BuildContext context,
    WidgetRef ref,
    FolderTree tree,
    Folder folder,
    _FolderAction action,
    List<Call> calls,
  ) async {
    final repo = ref.read(foldersRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    switch (action) {
      case _FolderAction.addChild:
        await _create(context, ref, parent: folder);
      case _FolderAction.rename:
        final renamed = await showFolderNameDialog(
          context,
          title: 'Renommer le dossier',
          action: 'Renommer',
          initial: folder.name,
          onSubmit: (name) => repo.rename(folder.id, name),
        );
        if (renamed) _refresh(ref);
      case _FolderAction.move:
        final target = await showMoveFolderDialog(context, tree, folder);
        if (target == null) return;
        try {
          await repo.move(folder.id, target.parentId);
          _refresh(ref);
        } catch (e) {
          messenger.showSnackBar(SnackBar(content: Text(folderErrorLabel(e))));
        }
      case _FolderAction.share:
        await showShareFolderDialog(context, folder);
      case _FolderAction.leave:
        final userId = ref.read(currentSessionProvider)?.user.id;
        if (userId == null) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Quitter « ${folder.name} » ?'),
            content: Text(
              'Ce dossier et ses enregistrements disparaîtront de votre liste. '
              '${folder.ownerName ?? 'Son propriétaire'} pourra vous le repartager.',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Quitter')),
            ],
          ),
        );
        if (ok != true) return;
        try {
          await repo.unshare(folder.id, userId);
          _refresh(ref);
        } catch (e) {
          messenger.showSnackBar(SnackBar(content: Text(folderErrorLabel(e))));
        }
      case _FolderAction.archive:
        try {
          await repo.setArchived(folder.id, !folder.archived);
          _refresh(ref);
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                folder.archived
                    ? '« ${folder.name} » désarchivé'
                    : '« ${folder.name} » archivé : masqué des listes, avec ses sous-dossiers',
              ),
            ),
          );
        } catch (e) {
          messenger.showSnackBar(SnackBar(content: Text(folderErrorLabel(e))));
        }
      case _FolderAction.delete:
        final subfolders = tree.selfAndDescendants(folder.id).length - 1;
        final count = tree.callCount(folder.id, calls);
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Supprimer « ${folder.name} » ?'),
            content: Text(
              [
                if (subfolders > 0) 'Ses $subfolders sous-dossier(s) seront aussi supprimés.',
                count == 0
                    ? 'Aucun enregistrement n’y est rangé.'
                    : 'Les $count enregistrement(s) rangés dedans restent dans la liste ; seul ce rangement disparaît.',
              ].join(' '),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
            ],
          ),
        );
        if (ok != true) return;
        try {
          await repo.delete(folder.id);
          _refresh(ref);
        } catch (e) {
          messenger.showSnackBar(SnackBar(content: Text(folderErrorLabel(e))));
        }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final treeAsync = ref.watch(folderTreeProvider);
    final calls = ref.watch(callsProvider).value ?? const <Call>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Dossiers de rangement', style: Theme.of(context).textTheme.titleMedium)),
            FilledButton.tonalIcon(
              onPressed: treeAsync.hasValue ? () => _create(context, ref) : null,
              icon: const Icon(Icons.create_new_folder_outlined),
              label: const Text('Nouveau dossier'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Pour retrouver les enregistrements dans l’app : un enregistrement peut être rangé dans plusieurs '
          'dossiers. Rien n’est créé ni déplacé sur kDrive. Partager un dossier donne accès en lecture à ses '
          'sous-dossiers et à leurs enregistrements.',
          style: TextStyle(color: colors.muted),
        ),
        const SizedBox(height: 12),
        treeAsync.when(
          data: (tree) {
            if (tree.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text('Aucun dossier pour l’instant.', style: TextStyle(color: colors.muted)),
              );
            }
            return Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final (folder, depth) in tree.flatten())
                    ListTile(
                      dense: true,
                      // Archivé (lui-même ou sous un dossier archivé) : grisé.
                      textColor: tree.isArchived(folder.id) ? colors.muted : null,
                      iconColor: tree.isArchived(folder.id) ? colors.muted : null,
                      contentPadding: EdgeInsets.only(left: 16 + depth * 24.0, right: 4),
                      leading: Icon(
                        tree.isArchived(folder.id)
                            ? Icons.inventory_2_outlined
                            : !folder.isOwner || folder.sharedWith > 0
                            ? Icons.folder_shared_outlined
                            : tree.children(folder.id).isEmpty
                            ? Icons.folder_outlined
                            : Icons.folder_copy_outlined,
                        size: 20,
                      ),
                      title: Text(folder.name),
                      subtitle: Text(
                        [
                          _countLabel(tree.callCount(folder.id, calls)),
                          if (!folder.isOwner) 'partagé par ${folder.ownerName ?? 'un autre compte'}, lecture seule',
                          if (folder.sharedWith > 0) _sharedLabel(folder.sharedWith),
                          if (folder.archived) 'archivé' else if (tree.isArchived(folder.id)) 'archivé avec son parent',
                        ].join(' · '),
                        style: TextStyle(color: colors.muted),
                      ),
                      trailing: PopupMenuButton<_FolderAction>(
                        tooltip: 'Actions sur ${folder.name}',
                        onSelected: (action) => _onAction(context, ref, tree, folder, action, calls),
                        itemBuilder: (_) => _menuItems(tree, folder),
                      ),
                    ),
                ],
              ),
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) =>
              Text('Dossiers indisponibles : ${toApiException(e)}', style: TextStyle(color: colors.danger)),
        ),
      ],
    );
  }
}

/// Propriétaire : toutes les actions. Dossier partagé avec le compte : le quitter seulement.
List<PopupMenuEntry<_FolderAction>> _menuItems(FolderTree tree, Folder folder) {
  if (!folder.isOwner) {
    return [
      PopupMenuItem(
        value: _FolderAction.leave,
        // Partagé avec son parent : c'est le parent qu'on quitte.
        enabled: folder.parentId == null,
        child: const ListTile(leading: Icon(Icons.logout), title: Text('Quitter le partage…')),
      ),
    ];
  }
  return [
    const PopupMenuItem(
      value: _FolderAction.addChild,
      child: ListTile(leading: Icon(Icons.create_new_folder_outlined), title: Text('Nouveau sous-dossier…')),
    ),
    const PopupMenuItem(
      value: _FolderAction.rename,
      child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Renommer…')),
    ),
    const PopupMenuItem(
      value: _FolderAction.move,
      child: ListTile(leading: Icon(Icons.drive_file_move_outlined), title: Text('Déplacer…')),
    ),
    const PopupMenuItem(
      value: _FolderAction.share,
      child: ListTile(leading: Icon(Icons.person_add_alt_outlined), title: Text('Partager…')),
    ),
    PopupMenuItem(
      value: _FolderAction.archive,
      // Archivé avec son parent : c'est le parent qu'on désarchive.
      enabled: folder.archived || !tree.isArchived(folder.id),
      child: ListTile(
        leading: Icon(folder.archived ? Icons.unarchive_outlined : Icons.archive_outlined),
        title: Text(folder.archived ? 'Désarchiver' : 'Archiver'),
      ),
    ),
    const PopupMenuItem(
      value: _FolderAction.delete,
      child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Supprimer…')),
    ),
  ];
}

String _sharedLabel(int n) => n == 1 ? 'partagé avec 1 personne' : 'partagé avec $n personnes';

String _countLabel(int n) => switch (n) {
  0 => 'vide',
  1 => '1 enregistrement',
  _ => '$n enregistrements',
};
