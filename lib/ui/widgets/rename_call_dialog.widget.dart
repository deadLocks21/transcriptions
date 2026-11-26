import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';

/// Ouvre la saisie du nouveau titre ; rafraîchit liste et détail après succès.
Future<void> showRenameCallDialog(BuildContext context, Call call) async {
  final renamed = await showDialog<Call>(context: context, builder: (_) => RenameCallDialog(call: call));
  if (renamed == null || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Renommé en « ${renamed.title} »')));
}

class RenameCallDialog extends ConsumerStatefulWidget {
  final Call call;

  const RenameCallDialog({super.key, required this.call});

  @override
  ConsumerState<RenameCallDialog> createState() => _RenameCallDialogState();
}

class _RenameCallDialogState extends ConsumerState<RenameCallDialog> {
  late final _controller = TextEditingController(text: widget.call.title)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.call.title.length);
  bool _saving = false;
  String? _error;

  String get _title => _controller.text.replaceAll(RegExp(r'\s+'), ' ').trim();
  bool get _canSave => !_saving && _title.isNotEmpty && _title != widget.call.title;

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
      final renamed = await ref.read(callsRepositoryProvider).rename(widget.call.id, _title);
      ref.invalidate(callDetailProvider(widget.call.id));
      ref.invalidate(callsProvider);
      if (mounted) Navigator.pop(context, renamed);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Échec du renommage : ${toApiException(e)}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final archived = widget.call.kdriveFolderPath != null || widget.call.dovetailUrl != null;
    return AlertDialog(
      title: const Text('Renommer l’appel'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              enabled: !_saving,
              maxLength: 200,
              decoration: InputDecoration(labelText: 'Titre', errorText: _error, errorMaxLines: 3),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 4),
            Text(
              archived
                  ? 'Le dossier et la vidéo sur kDrive, ainsi que la donnée Dovetail, sont renommés aussi.'
                  : 'Le dossier kDrive et la donnée Dovetail porteront ce titre.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: _canSave ? _save : null,
          child: _saving
              ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Renommer'),
        ),
      ],
    );
  }
}
