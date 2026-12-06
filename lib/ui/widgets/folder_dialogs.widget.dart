import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transcriptions/core/application/services/folders.service.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/folder.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/folders_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/ui/router/app_router.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';

/// Message lisible pour une opération sur les dossiers refusée par le serveur.
String folderErrorLabel(Object error) {
  final e = toApiException(error);
  return switch (e.code) {
    'folder_exists' => 'Un dossier porte déjà ce nom à cet endroit.',
    'invalid_request' when e.message?.contains('itself') ?? false =>
      'Impossible de déplacer un dossier dans lui-même ou l’un de ses sous-dossiers.',
    'not_found' => 'Ce dossier n’existe plus.',
    'forbidden' => 'Dossier partagé avec vous en lecture seule.',
    'account_not_found' => 'Aucun compte avec ce numéro. Le compte se crée côté serveur (user:create).',
    'invalid_phone_format' => 'Numéro de mobile français attendu (06 ou 07).',
    _ => e.toString(),
  };
}

/// Saisie d'un nom de dossier ; [onSubmit] lève en cas de refus (le dialogue reste ouvert avec l'erreur).
Future<bool> showFolderNameDialog(
  BuildContext context, {
  required String title,
  required String action,
  String initial = '',
  String? hint,
  required Future<void> Function(String name) onSubmit,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _FolderNameDialog(title: title, action: action, initial: initial, hint: hint, onSubmit: onSubmit),
    ) ??
    false;

class _FolderNameDialog extends StatefulWidget {
  final String title;
  final String action;
  final String initial;
  final String? hint;
  final Future<void> Function(String name) onSubmit;

  const _FolderNameDialog({
    required this.title,
    required this.action,
    required this.initial,
    required this.hint,
    required this.onSubmit,
  });

  @override
  State<_FolderNameDialog> createState() => _FolderNameDialogState();
}

class _FolderNameDialogState extends State<_FolderNameDialog> {
  late final _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);
  bool _saving = false;
  String? _error;

  String get _name => cleanFolderName(_controller.text);
  bool get _canSave => !_saving && _name.isNotEmpty && _name != widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_name);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = folderErrorLabel(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: 420,
      child: TextField(
        controller: _controller,
        autofocus: true,
        enabled: !_saving,
        maxLength: 80,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          labelText: 'Nom du dossier',
          helperText: widget.hint,
          errorText: _error,
          errorMaxLines: 3,
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Annuler')),
      FilledButton(
        onPressed: _canSave ? _save : null,
        child: _saving
            ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(widget.action),
      ),
    ],
  );
}

/// Choix du nouveau parent de [folder] ; renvoie `(parentId: …)` ou null si annulé.
Future<({String? parentId})?> showMoveFolderDialog(BuildContext context, FolderTree tree, Folder folder) =>
    showDialog<({String? parentId})>(
      context: context,
      builder: (context) {
        final muted = context.appColors.muted;
        Widget target(String label, String? parentId, int depth, {bool root = false}) {
          final current = folder.parentId == parentId;
          return ListTile(
            dense: true,
            contentPadding: EdgeInsets.only(left: 24 + depth * 20.0, right: 24),
            leading: Icon(root ? Icons.home_outlined : Icons.folder_outlined, size: 20),
            title: Text(label),
            trailing: current ? Text('actuel', style: TextStyle(color: muted)) : null,
            enabled: !current,
            onTap: () => Navigator.pop(context, (parentId: parentId)),
          );
        }

        return AlertDialog(
          title: Text('Déplacer « ${folder.name} »'),
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          content: SizedBox(
            width: 420,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: ListView(
                shrinkWrap: true,
                children: [
                  target('Racine', null, 0, root: true),
                  // Ses propres dossiers seulement (un dossier partagé avec lui est en lecture seule).
                  for (final (f, depth) in tree.flatten(excludeSubtreeOf: folder.id))
                    if (f.isOwner) target(f.name, f.id, depth + 1),
                ],
              ),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler'))],
        );
      },
    );

/// Choix des dossiers où ranger [call] ; rafraîchit liste et détail après succès.
Future<void> showCallFoldersDialog(BuildContext context, Call call) async {
  final saved = await showDialog<Call>(
    context: context,
    builder: (_) => CallFoldersDialog(call: call),
  );
  if (saved == null || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rangement enregistré')));
}

class CallFoldersDialog extends ConsumerStatefulWidget {
  final Call call;

  const CallFoldersDialog({super.key, required this.call});

  @override
  ConsumerState<CallFoldersDialog> createState() => _CallFoldersDialogState();
}

class _CallFoldersDialogState extends ConsumerState<CallFoldersDialog> {
  Set<String>? _selected;
  bool _saving = false;
  String? _error;

  Future<void> _save(FolderTree tree) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // Les dossiers supprimés entre-temps sont écartés.
      final ids = _selected!.where(tree.byId.containsKey).toList();
      final saved = await ref.read(callsRepositoryProvider).updateFolders(widget.call.id, ids);
      ref.invalidate(callDetailProvider(widget.call.id));
      ref.invalidate(callsProvider);
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Échec de l’enregistrement : ${toApiException(e)}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final treeAsync = ref.watch(folderTreeProvider);
    final tree = treeAsync.value;
    if (tree != null) _selected ??= widget.call.folderIds.where(tree.byId.containsKey).toSet();
    final text = Theme.of(context).textTheme;
    final danger = context.appColors.danger;

    final Widget body;
    if (tree == null) {
      body = treeAsync.hasError
          ? Text('Dossiers indisponibles : ${toApiException(treeAsync.error!)}', style: TextStyle(color: danger))
          : const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            );
    } else if (!tree.byId.values.any((f) => f.isOwner)) {
      body = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Text(
          'Aucun dossier pour l’instant. Créez votre arborescence dans les réglages.',
          style: text.bodyMedium,
        ),
      );
    } else {
      body = ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final (folder, depth) in tree.flatten())
              // Ses propres dossiers seulement ; archivés masqués, sauf s'ils mènent à un
              // dossier déjà coché (pas de retrait silencieux).
              if (folder.isOwner &&
                  (!tree.isArchived(folder.id) || tree.selfAndDescendants(folder.id).any(_selected!.contains)))
              CheckboxListTile(
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.only(left: 16 + depth * 24.0, right: 24),
                // Tiret : un sous-dossier est coché (repère visuel, le parent n'est pas affecté).
                tristate: true,
                value: _selected!.contains(folder.id)
                    ? true
                    : tree.selfAndDescendants(folder.id).any(_selected!.contains)
                    ? null
                    : false,
                // Clic sur un tiret : coche le dossier lui-même.
                onChanged: _saving
                    ? null
                    : (_) => setState(
                        () => _selected!.contains(folder.id) ? _selected!.remove(folder.id) : _selected!.add(folder.id),
                      ),
                title: Text(tree.isArchived(folder.id) ? '${folder.name} (archivé)' : folder.name),
              ),
          ],
        ),
      );
    }

    return AlertDialog(
      title: const Text('Ranger dans des dossiers'),
      contentPadding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(widget.call.title, style: text.bodySmall),
            ),
            Flexible(child: body),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Text(_error!, style: TextStyle(color: danger)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () {
                  final router = GoRouter.of(context);
                  Navigator.pop(context);
                  router.push(AppRoutes.settings);
                },
          child: const Text('Gérer les dossiers'),
        ),
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: _saving || tree == null || !tree.byId.values.any((f) => f.isOwner) ? null : () => _save(tree),
          child: _saving
              ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Enregistrer'),
        ),
      ],
    );
  }
}
