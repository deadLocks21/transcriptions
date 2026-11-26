import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/application/services/participants.service.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';

/// Ouvre l'import de données déjà transcrites dans Dovetail (liens collés).
Future<void> showDovetailImportDialog(BuildContext context) async {
  final count = await showDialog<int>(context: context, builder: (_) => const DovetailImportDialog());
  if (count == null || count == 0 || !context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(count == 1 ? 'Import lancé' : '$count imports lancés')));
}

/// Message lisible pour un lien refusé par le serveur.
String importErrorLabel(ApiException e) => switch (e.code) {
  'already_imported' => 'déjà importé',
  'not_found' => 'introuvable dans Dovetail',
  'no_media' => 'aucune vidéo ni aucun audio dans cette donnée',
  'dovetail_unavailable' => 'Dovetail injoignable, réessayez',
  'invalid_request' => 'lien Dovetail attendu (…/data/…)',
  _ => e.toString(),
};

/// Un lien par ligne ; les liens refusés restent affichés avec leur erreur.
class DovetailImportDialog extends ConsumerStatefulWidget {
  const DovetailImportDialog({super.key});

  @override
  ConsumerState<DovetailImportDialog> createState() => _DovetailImportDialogState();
}

class _DovetailImportDialogState extends ConsumerState<DovetailImportDialog> {
  final _links = TextEditingController();
  final _participants = TextEditingController();
  bool _busy = false;
  int _imported = 0;
  Map<String, String> _errors = const {};

  List<String> get _pending =>
      _links.text.split(RegExp(r'\s+')).map((s) => s.trim()).where((s) => s.isNotEmpty).toSet().toList();

  @override
  void dispose() {
    _links.dispose();
    _participants.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final links = _pending;
    if (links.isEmpty) return;
    setState(() => _busy = true);
    final repo = ref.read(callsRepositoryProvider);
    final participants = parseParticipants(_participants.text);
    final errors = <String, String>{};
    for (final link in links) {
      try {
        await repo.importFromDovetail(link, participants: participants);
        _imported++;
      } catch (e) {
        errors[link] = importErrorLabel(toApiException(e));
      }
    }
    ref.invalidate(callsProvider);
    if (!mounted) return;
    if (errors.isEmpty) {
      Navigator.pop(context, _imported);
      return;
    }
    setState(() {
      _busy = false;
      _errors = errors;
      _links.text = errors.keys.join('\n');
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final danger = Theme.of(context).colorScheme.error;
    return AlertDialog(
      title: const Text('Importer depuis Dovetail'),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pour les enregistrements déjà transcrits dans Dovetail : la vidéo est récupérée et archivée '
              'sur kDrive avec la transcription. Rien n’est renvoyé à Dovetail.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _links,
              autofocus: true,
              enabled: !_busy,
              minLines: 2,
              maxLines: 6,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Liens des transcriptions',
                hintText: 'https://….dovetail.com/data/…  (un par ligne)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _participants,
              enabled: !_busy,
              decoration: const InputDecoration(
                labelText: 'Participants (optionnel)',
                hintText: 'Camille Martin, Bruno Diaz',
              ),
            ),
            if (_errors.isNotEmpty) ...[
              const SizedBox(height: 12),
              if (_imported > 0) Text('$_imported import(s) lancé(s). À corriger :', style: text.bodySmall),
              for (final MapEntry(key: link, value: error) in _errors.entries)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('$link — $error', style: text.bodySmall?.copyWith(color: danger)),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, _imported),
          child: Text(_imported > 0 ? 'Fermer' : 'Annuler'),
        ),
        FilledButton(
          onPressed: _busy || _pending.isEmpty ? null : _submit,
          child: _busy
              ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(_pending.length > 1 ? 'Importer ${_pending.length} liens' : 'Importer'),
        ),
      ],
    );
  }
}
