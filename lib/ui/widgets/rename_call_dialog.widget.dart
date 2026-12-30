import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/transcript.dart';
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

  /// Titres proposés par Claude ; null tant qu'aucune réponse n'est arrivée.
  List<String>? _proposed;
  bool _proposing = false;
  bool _proposalFailed = false;

  String get _title => _controller.text.replaceAll(RegExp(r'\s+'), ' ').trim();
  bool get _canSave => !_saving && _title.isNotEmpty && _title != widget.call.title;

  @override
  void initState() {
    super.initState();
    // Sans transcription, il n'y a rien à résumer : pas de proposition, pas de dépense.
    if (widget.call.transcript.status == TranscriptStatus.ready) unawaited(_propose());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Demande des titres au serveur (quota, modèle indisponible : on n'insiste pas,
  /// le titre reste modifiable à la main).
  Future<void> _propose() async {
    if (_proposing) return;
    setState(() {
      _proposing = true;
      _proposalFailed = false;
    });
    try {
      final info = await ref.read(serverInfoProvider.future);
      // Serveur sans abonnement ni clé Claude : le dialogue reste celui d'avant.
      if (!info.titles) return;
      final titles = await ref.read(callsRepositoryProvider).suggestTitles(widget.call.id);
      if (mounted) setState(() => _proposed = titles);
    } catch (_) {
      if (mounted) setState(() => _proposalFailed = true);
    } finally {
      if (mounted) setState(() => _proposing = false);
    }
  }

  /// Titre proposé repris dans le champ (modifiable avant de valider).
  void _use(String title) {
    _controller.value = TextEditingValue(text: title, selection: TextSelection.collapsed(offset: title.length));
    setState(() {});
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
            ..._proposals(context),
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

  /// Bloc « Titres proposés » : rien tant qu'il n'y a ni attente, ni réponse, ni échec.
  List<Widget> _proposals(BuildContext context) {
    final titles = _proposed;
    if (!_proposing && !_proposalFailed && titles == null) return const [];
    final text = Theme.of(context).textTheme;
    return [
      const SizedBox(height: 16),
      Row(
        children: [
          const Icon(Icons.auto_awesome_outlined, size: 16),
          const SizedBox(width: 6),
          Expanded(child: Text('Titres proposés', style: text.labelLarge, overflow: TextOverflow.ellipsis)),
          if (_proposing)
            const SizedBox.shrink()
          else if (_proposalFailed)
            TextButton(onPressed: _saving ? null : _propose, child: const Text('Réessayer'))
          else
            IconButton(
              tooltip: 'Autres propositions',
              visualDensity: VisualDensity.compact,
              onPressed: _saving ? null : _propose,
              icon: const Icon(Icons.refresh, size: 18),
            ),
        ],
      ),
      if (_proposing)
        Row(
          children: [
            const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 8),
            Text('Claude lit la transcription…', style: text.bodySmall),
          ],
        )
      else if (_proposalFailed)
        Text('Proposition indisponible pour le moment.', style: text.bodySmall)
      else if (titles == null || titles.isEmpty)
        Text('Aucun titre à proposer.', style: text.bodySmall)
      else
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final title in titles)
              ActionChip(
                // Titre long : coupé dans la pastille, repris en entier dans le champ.
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                onPressed: _saving ? null : () => _use(title),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
    ];
  }
}
