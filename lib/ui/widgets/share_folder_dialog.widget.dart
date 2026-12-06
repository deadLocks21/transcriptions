import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/domain/model/folder.dart';
import 'package:transcriptions/core/domain/model/phone_number.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/folders_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/widgets/folder_dialogs.widget.dart';

/// Partage de [folder] en lecture : ajout par numéro de mobile d'un compte
/// existant, liste des comptes et retrait.
Future<void> showShareFolderDialog(BuildContext context, Folder folder) => showDialog<void>(
  context: context,
  builder: (_) => ShareFolderDialog(folder: folder),
);

class ShareFolderDialog extends ConsumerStatefulWidget {
  final Folder folder;

  const ShareFolderDialog({super.key, required this.folder});

  @override
  ConsumerState<ShareFolderDialog> createState() => _ShareFolderDialogState();
}

class _ShareFolderDialogState extends ConsumerState<ShareFolderDialog> {
  final _phone = TextEditingController();
  List<FolderShare>? _shares;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  /// Le nombre de partages s'affiche dans les réglages : la liste des dossiers suit.
  void _changed(List<FolderShare> shares) {
    ref.invalidate(folderTreeProvider);
    ref.invalidate(callsProvider);
    setState(() => _shares = shares);
  }

  Future<void> _run(Future<void> Function() body) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await body();
    } catch (e) {
      if (mounted) setState(() => _error = folderErrorLabel(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() async {
    try {
      final shares = await ref.read(foldersRepositoryProvider).shares(widget.folder.id);
      if (mounted) setState(() => _shares = shares);
    } catch (e) {
      if (mounted) setState(() => _error = folderErrorLabel(e));
    }
  }

  Future<void> _add() async {
    final PhoneNumber phone;
    try {
      phone = PhoneNumber.parse(_phone.text);
    } on FormatException {
      setState(() => _error = 'Numéro de mobile français attendu (06 ou 07).');
      return;
    }
    await _run(() async {
      final shares = await ref.read(foldersRepositoryProvider).share(widget.folder.id, phone.e164);
      _phone.clear();
      if (mounted) _changed(shares);
    });
  }

  Future<void> _remove(FolderShare share) => _run(() async {
    await ref.read(foldersRepositoryProvider).unshare(widget.folder.id, share.userId);
    if (mounted) _changed(_shares!.where((s) => s.userId != share.userId).toList());
  });

  String _phoneLabel(String e164) {
    try {
      return PhoneNumber.parse(e164).display;
    } on FormatException {
      return e164;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final shares = _shares;
    return AlertDialog(
      title: Text('Partager « ${widget.folder.name} »'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'En lecture seule : la personne voit ce dossier, ses sous-dossiers et les enregistrements '
              'qui y sont rangés (lecture, transcription, exports). Elle ne peut rien modifier.',
              style: TextStyle(color: colors.muted),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _phone,
                    enabled: !_busy,
                    keyboardType: TextInputType.phone,
                    autofocus: true,
                    onSubmitted: (_) => _add(),
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'Mobile du compte',
                      hintText: '06 12 34 56 78',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _busy ? null : _add, child: const Text('Partager')),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: TextStyle(color: colors.danger)),
              ),
            const SizedBox(height: 16),
            if (shares == null && _error == null)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (shares != null && shares.isEmpty)
              Text('Partagé avec personne pour l’instant.', style: TextStyle(color: colors.muted))
            else if (shares != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final s in shares)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.person_outline),
                        title: Text(s.name.isEmpty ? _phoneLabel(s.phoneNumber) : s.name),
                        subtitle: s.name.isEmpty ? null : Text(_phoneLabel(s.phoneNumber)),
                        trailing: IconButton(
                          tooltip: 'Retirer le partage',
                          onPressed: _busy ? null : () => _remove(s),
                          icon: const Icon(Icons.person_remove_outlined),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer'))],
    );
  }
}
