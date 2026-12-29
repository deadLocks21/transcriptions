import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:transcriptions/core/application/services/participants.service.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/transcript.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/transcript_providers.dart';
import 'package:transcriptions/ui/pages/call_detail/player/call_player.controller.dart';
import 'package:transcriptions/ui/pages/call_detail/player/call_player.widget.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/utils/format.dart';

/// Transcription de l'appel : en attente de Dovetail, ou consultable et corrigeable.
class TranscriptSection extends StatelessWidget {
  final Call call;

  /// Affiché quand il n'y a pas (encore) de transcription corrigeable (ex. aperçu de la diarisation).
  final Widget? fallback;

  /// Instant cité : la réplique dite à ce moment est affichée et mise en évidence.
  final Duration? startAt;

  const TranscriptSection({super.key, required this.call, this.fallback, this.startAt});

  @override
  Widget build(BuildContext context) => switch (call.transcript.status) {
    TranscriptStatus.ready => TranscriptEditor(call: call, startAt: startAt),
    TranscriptStatus.waiting || TranscriptStatus.unavailable => _TranscriptPending(call: call),
    TranscriptStatus.none => fallback ?? const SizedBox.shrink(),
  };
}

TextStyle? _titleStyle(BuildContext context) =>
    Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);

void _snack(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

class _TranscriptPending extends ConsumerStatefulWidget {
  final Call call;

  const _TranscriptPending({required this.call});

  @override
  ConsumerState<_TranscriptPending> createState() => _TranscriptPendingState();
}

class _TranscriptPendingState extends ConsumerState<_TranscriptPending> {
  bool _checking = false;

  Future<void> _check() async {
    setState(() => _checking = true);
    try {
      final call = await ref.read(callsRepositoryProvider).refreshTranscript(widget.call.id);
      ref.invalidate(callDetailProvider(widget.call.id));
      ref.invalidate(callsProvider);
      if (mounted && call.transcript.status != TranscriptStatus.ready) {
        _snack(context, 'Pas encore prête dans Dovetail.');
      }
    } catch (e) {
      if (mounted) _snack(context, 'Vérification impossible : ${toApiException(e)}');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = context.appColors.muted;
    final waiting = widget.call.transcript.status == TranscriptStatus.waiting;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(waiting ? Icons.hourglass_top : Icons.help_outline, color: muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Transcription', style: _titleStyle(context)),
                  const SizedBox(height: 4),
                  Text(
                    waiting
                        ? 'Dovetail transcrit l’enregistrement. Elle apparaîtra ici et sur kDrive dès qu’elle '
                              'sera prête (vérification automatique).'
                        : 'Aucune transcription trouvée dans Dovetail après plusieurs jours.',
                    style: TextStyle(color: muted),
                  ),
                ],
              ),
            ),
            // Vérifier relance la récupération côté serveur : propriétaire seulement.
            if (widget.call.isOwner) ...[
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: _checking ? null : _check,
                child: _checking
                    ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Vérifier maintenant'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Transcription prête : recherche, correction du texte, voix et noms.
class TranscriptEditor extends ConsumerStatefulWidget {
  final Call call;
  final Duration? startAt;

  const TranscriptEditor({super.key, required this.call, this.startAt});

  @override
  ConsumerState<TranscriptEditor> createState() => _TranscriptEditorState();
}

class _TranscriptEditorState extends ConsumerState<TranscriptEditor> {
  static const _preview = 60;
  final _search = TextEditingController();
  late bool _all = widget.startAt != null;
  int? _editing;

  final _citedKey = GlobalKey();
  bool _scrolled = false;

  /// Réplique citée : la dernière commencée à cet instant (donné à la seconde près).
  int? _citedLine(CallTranscript t) => switch (widget.startAt) {
    final at? => t.lines.where((l) => l.start < at.inSeconds + 1).lastOrNull?.id,
    null => null,
  };

  /// Une seule fois, quand la transcription est là.
  void _scrollToCited() {
    if (_scrolled) return;
    _scrolled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cited = _citedKey.currentContext;
      if (cited != null) Scrollable.ensureVisible(cited, alignment: 0.3, duration: const Duration(milliseconds: 300));
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _downloading = false;

  /// Télécharge les sous-titres WebVTT (version corrigée, noms des voix compris).
  Future<void> _downloadVtt() async {
    setState(() => _downloading = true);
    try {
      final vtt = await ref.read(callsRepositoryProvider).transcriptVtt(widget.call.id);
      final base = widget.call.title.replaceAll(RegExp(r'[\\/:*?"<>|]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      final path = await ref
          .read(fileSaverProvider)
          .save('${base.isEmpty ? 'transcription' : base}.vtt', Uint8List.fromList(utf8.encode(vtt)), extension: 'vtt');
      if (path != null && mounted) _snack(context, 'Sous-titres enregistrés : $path');
    } catch (e) {
      if (mounted) _snack(context, 'Téléchargement impossible : ${toApiException(e)}');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  CallTranscriptControllerProvider get _provider => callTranscriptControllerProvider(widget.call.id);

  /// Enregistre ; false (et message) si le serveur refuse.
  Future<bool> _apply(TranscriptEdit edit) async {
    try {
      await ref.read(_provider.notifier).apply(edit);
      return true;
    } catch (e) {
      if (mounted) _snack(context, 'Échec de l’enregistrement : ${toApiException(e)}');
      return false;
    }
  }

  Future<void> _reload(CallTranscript t) async {
    if (t.editedAt != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Recharger depuis Dovetail ?'),
          content: const Text(
            'Vos corrections de texte et de voix seront perdues (les noms donnés aux voix sont gardés), '
            'et transcription.md sera réécrit sur kDrive.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Recharger')),
          ],
        ),
      );
      if (ok != true) return;
    }
    try {
      await ref.read(_provider.notifier).refresh(overwrite: true);
      if (mounted) _snack(context, 'Transcription rechargée depuis Dovetail');
    } catch (e) {
      if (mounted) _snack(context, 'Rechargement impossible : ${toApiException(e)}');
    }
  }

  Future<void> _delete(TranscriptLine line) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette réplique ?'),
        content: Text('« ${_excerpt(line.text, 120)} »'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok == true) await _apply(TranscriptEdit(lines: [LineEdit(line.id, deleted: true)]));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_provider);
    final colors = context.appColors;
    final t = async.value;
    if (t == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: async.hasError
              ? Text(
                  'Transcription indisponible : ${toApiException(async.error!)}',
                  style: TextStyle(color: colors.danger),
                )
              : const Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final query = searchKey(_search.text);
    final matches = query.isEmpty
        ? t.lines
        : t.lines
              .where((l) => searchKey(l.text).contains(query) || searchKey(t.displayName(l.speaker)).contains(query))
              .toList();
    final shown = _all || query.isNotEmpty ? matches : matches.take(_preview).toList();
    final cited = _citedLine(t);
    if (cited != null) _scrollToCited();
    // Fin de chaque réplique pour la lecture : début de la suivante dans la transcription complète.
    final nextStarts = {for (var i = 0; i < t.lines.length - 1; i++) t.lines[i].id: t.lines[i + 1].start};

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Transcription', style: _titleStyle(context))),
                if (_downloading)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                PopupMenuButton<VoidCallback>(
                  tooltip: 'Plus d’actions',
                  onSelected: (run) => run(),
                  itemBuilder: (_) => [
                    if (widget.call.isOwner)
                      PopupMenuItem(
                        value: () => showVoiceNamesDialog(context, widget.call, t, _apply),
                        child: const ListTile(
                          leading: Icon(Icons.record_voice_over_outlined),
                          title: Text('Nommer les voix…'),
                        ),
                      ),
                    PopupMenuItem(
                      value: _downloadVtt,
                      enabled: !_downloading,
                      child: const ListTile(
                        leading: Icon(Icons.download_outlined),
                        title: Text('Télécharger les sous-titres (.vtt)'),
                      ),
                    ),
                    if (widget.call.dovetailUrl != null && widget.call.isOwner)
                      PopupMenuItem(
                        value: () => _reload(t),
                        child: const ListTile(leading: Icon(Icons.refresh), title: Text('Recharger depuis Dovetail…')),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            _Facts(call: widget.call, transcript: t),
            const SizedBox(height: 12),
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 20),
                hintText: 'Rechercher dans la transcription',
                border: const OutlineInputBorder(),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Effacer la recherche',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
            ),
            if (query.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  matches.isEmpty ? 'Aucune réplique trouvée' : '${matches.length} réplique(s) trouvée(s)',
                  style: TextStyle(color: colors.muted),
                ),
              ),
            const SizedBox(height: 8),
            for (final line in shown)
              _LineTile(
                key: line.id == cited ? _citedKey : ValueKey(line.id),
                cited: line.id == cited,
                call: widget.call,
                nextStart: nextStarts[line.id],
                transcript: t,
                line: line,
                editing: _editing == line.id,
                onEdit: () => setState(() => _editing = line.id),
                onCancel: () => setState(() => _editing = null),
                onSave: (text) async {
                  final ok = await _apply(TranscriptEdit(lines: [LineEdit(line.id, text: text)]));
                  if (ok && mounted) setState(() => _editing = null);
                },
                onSpeaker: (speaker) => _apply(TranscriptEdit(lines: [LineEdit(line.id, speaker: speaker)])),
                onDelete: () => _delete(line),
              ),
            if (shown.length < matches.length)
              TextButton(
                onPressed: () => setState(() => _all = true),
                child: Text('Afficher les ${matches.length} répliques'),
              ),
          ],
        ),
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  final Call call;
  final CallTranscript transcript;

  const _Facts({required this.call, required this.transcript});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    // Le résumé de l'appel est rafraîchi pendant l'écriture kDrive ; la transcription, elle, non.
    final kdrive = call.transcript.kdrive ?? transcript.kdrive;
    final edited = call.transcript.editedAt ?? transcript.editedAt;
    final (IconData icon, String label, Color color) = switch (kdrive) {
      KdriveSync.written => (Icons.cloud_done_outlined, 'kDrive à jour', colors.success),
      KdriveSync.pending => (Icons.cloud_upload_outlined, 'Écriture sur kDrive…', colors.muted),
      KdriveSync.failed => (Icons.cloud_off_outlined, 'kDrive : échec, nouvel essai automatique', colors.danger),
    };
    final parts = [
      '${transcript.lines.length} répliques',
      transcript.source == TranscriptSource.dovetail ? 'transcrite par Dovetail' : 'diarisation audio + vidéo',
      if (edited != null) 'corrigée le ${DateFormat("d MMM 'à' HH:mm", 'fr').format(edited)}',
    ];
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(parts.join(' · '), style: TextStyle(color: colors.muted)),
        Tooltip(
          message: kdrive == KdriveSync.failed ? (transcript.kdriveError ?? '') : 'transcription.md',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 4),
              Text(label, style: TextStyle(color: color)),
            ],
          ),
        ),
      ],
    );
  }
}

String _excerpt(String text, int max) => text.length <= max ? text : '${text.substring(0, max).trimRight()}…';

/// Réplique en cours de lecture (surlignée).
const currentLineKey = ValueKey('transcript-current-line');

/// Réplique citée par l'assistant (mise en évidence à l'ouverture).
const citedLineKey = ValueKey('transcript-cited-line');

/// Valeur spéciale du menu des voix : saisir un autre nom.
const _otherSpeaker = '\u0000other';

class _LineTile extends StatefulWidget {
  final Call call;
  final CallTranscript transcript;
  final TranscriptLine line;
  final bool editing;
  final VoidCallback onEdit;
  final VoidCallback onCancel;
  final Future<void> Function(String text) onSave;
  final Future<void> Function(String speaker) onSpeaker;
  final VoidCallback onDelete;

  /// Début de la réplique suivante (fin de celle-ci pour le surlignage pendant la lecture).
  final double? nextStart;

  /// Réplique citée par l'assistant.
  final bool cited;

  const _LineTile({
    super.key,
    required this.call,
    required this.transcript,
    required this.line,
    required this.editing,
    required this.onEdit,
    required this.onCancel,
    required this.onSave,
    required this.onSpeaker,
    required this.onDelete,
    this.nextStart,
    this.cited = false,
  });

  @override
  State<_LineTile> createState() => _LineTileState();
}

class _LineTileState extends State<_LineTile> {
  TextEditingController? _controller;
  bool _saving = false;

  @override
  void didUpdateWidget(covariant _LineTile old) {
    super.didUpdateWidget(old);
    if (!widget.editing) {
      _controller?.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _controller!.text.trim();
    if (text.isEmpty || _saving) return;
    if (text == widget.line.text) return widget.onCancel();
    setState(() => _saving = true);
    await widget.onSave(text);
    if (mounted) setState(() => _saving = false);
  }

  /// Voix de la transcription puis participants pas encore associés à une voix.
  List<(String value, String label)> _speakerChoices() {
    final t = widget.transcript;
    final voices = [for (final s in t.speakers) (s, t.displayName(s))];
    final taken = voices.map((v) => searchKey(v.$2)).toSet();
    return [
      ...voices,
      for (final p in widget.call.participants)
        if (!taken.contains(searchKey(p))) (p, p),
    ];
  }

  Future<void> _pickSpeaker(String value) async {
    if (value == _otherSpeaker) {
      final name = await showDialog<String>(context: context, builder: (_) => const _OtherSpeakerDialog());
      if (name != null && name.trim().isNotEmpty) await widget.onSpeaker(name.trim());
    } else if (value != widget.line.speaker) {
      await widget.onSpeaker(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final line = widget.line;
    final name = widget.transcript.displayName(line.speaker);
    final compact = isCompactWidth(context);
    final callId = widget.call.id;
    // Réplique en cours de lecture : surlignée (reconstruite seulement quand elle change).
    return Consumer(
      builder: (context, ref, child) {
        final current = ref.watch(
          callPlayerProvider(callId).select((s) {
            final ms = s.position.inMilliseconds;
            return s.opened && ms >= line.start * 1000 && (widget.nextStart == null || ms < widget.nextStart! * 1000);
          }),
        );
        return DecoratedBox(
          key: current
              ? currentLineKey
              : widget.cited
              ? citedLineKey
              : null,
          decoration: BoxDecoration(
            color: current
                ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.4)
                : widget.cited
                ? Theme.of(context).colorScheme.tertiaryContainer.withValues(alpha: 0.6)
                : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: child,
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SizedBox(
                width: compact ? 52 : 64,
                child: Consumer(
                  builder: (context, ref, _) {
                    final label = Text(
                      formatTimestamp(line.start),
                      style: TextStyle(color: colors.muted, fontSize: 13),
                    );
                    if (!CallPlayerCard.canShow(ref, widget.call)) return label;
                    return Tooltip(
                      message: 'Lire à partir de ${formatTimestamp(line.start)}',
                      child: InkWell(
                        onTap: () => ref
                            .read(callPlayerProvider(callId).notifier)
                            .playFrom(Duration(milliseconds: (line.start * 1000).round())),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(child: label),
                            Icon(Icons.play_arrow, size: 14, color: colors.muted),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PopupMenuButton<String>(
                    enabled: widget.call.isOwner,
                    tooltip: 'Changer l’intervenant de cette réplique',
                    onSelected: _pickSpeaker,
                    itemBuilder: (_) => [
                      for (final (value, label) in _speakerChoices())
                        CheckedPopupMenuItem(value: value, checked: value == line.speaker, child: Text(label)),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: _otherSpeaker, child: Text('Autre personne…')),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (widget.call.isOwner) Icon(Icons.arrow_drop_down, size: 18, color: colors.muted),
                          if (line.edited)
                            Tooltip(
                              message: 'Corrigée dans l’app',
                              child: Icon(Icons.edit_note, size: 16, color: colors.info),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (widget.editing) _editor(context) else _text(context),
                ],
              ),
            ),
            // Appel partagé avec le compte : lecture seule.
            if (!widget.call.isOwner)
              const SizedBox.shrink()
            else if (!widget.editing && compact)
              PopupMenuButton<VoidCallback>(
                tooltip: 'Actions sur la réplique',
                iconSize: 18,
                onSelected: (run) => run(),
                itemBuilder: (_) => [
                  PopupMenuItem(value: widget.onEdit, child: const Text('Corriger')),
                  PopupMenuItem(value: widget.onDelete, child: const Text('Supprimer')),
                ],
              )
            else if (!widget.editing) ...[
              IconButton(
                tooltip: 'Corriger la réplique',
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                onPressed: widget.onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Supprimer la réplique',
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                onPressed: widget.onDelete,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _text(BuildContext context) => InkWell(
    onTap: widget.call.isOwner ? widget.onEdit : null,
    child: Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(widget.line.text)),
  );

  Widget _editor(BuildContext context) {
    _controller ??= TextEditingController(text: widget.line.text);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onCancel,
        const SingleActivator(LogicalKeyboardKey.enter, meta: true): _save,
        const SingleActivator(LogicalKeyboardKey.enter, control: true): _save,
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            enabled: !_saving,
            minLines: 2,
            maxLines: null,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              helperText: '⌘ Entrée pour enregistrer, Échap pour annuler',
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(onPressed: _saving ? null : widget.onCancel, child: const Text('Annuler')),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _saving || _controller!.text.trim().isEmpty ? null : _save,
                child: _saving
                    ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Enregistrer'),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _OtherSpeakerDialog extends StatefulWidget {
  const _OtherSpeakerDialog();

  @override
  State<_OtherSpeakerDialog> createState() => _OtherSpeakerDialogState();
}

class _OtherSpeakerDialogState extends State<_OtherSpeakerDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Qui parle ?'),
    content: SizedBox(
      width: 380,
      child: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 80,
        onChanged: (_) => setState(() {}),
        onSubmitted: (v) => Navigator.pop(context, v),
        decoration: const InputDecoration(labelText: 'Nom', helperText: 'Ajouté aussi aux participants'),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
      FilledButton(
        onPressed: _controller.text.trim().isEmpty ? null : () => Navigator.pop(context, _controller.text),
        child: const Text('Valider'),
      ),
    ],
  );
}

/// Nom de chaque voix (« Participant 1 » → « Camille Martin »), repris partout et sur kDrive.
Future<void> showVoiceNamesDialog(
  BuildContext context,
  Call call,
  CallTranscript transcript,
  Future<bool> Function(TranscriptEdit edit) apply,
) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => VoiceNamesDialog(call: call, transcript: transcript, apply: apply),
  );
  if (saved == true && context.mounted) _snack(context, 'Noms des voix enregistrés');
}

class VoiceNamesDialog extends ConsumerStatefulWidget {
  final Call call;
  final CallTranscript transcript;
  final Future<bool> Function(TranscriptEdit edit) apply;

  const VoiceNamesDialog({super.key, required this.call, required this.transcript, required this.apply});

  @override
  ConsumerState<VoiceNamesDialog> createState() => _VoiceNamesDialogState();
}

class _VoiceNamesDialogState extends ConsumerState<VoiceNamesDialog> {
  final Map<String, TextEditingController> _fields = {};
  bool _saving = false;

  /// Réplique représentative d'une voix : la première assez longue pour la reconnaître.
  TranscriptLine _sample(String speaker) {
    final lines = widget.transcript.lines.where((l) => l.speaker == speaker);
    return lines.firstWhere((l) => l.text.length >= 40, orElse: () => lines.first);
  }

  Future<void> _save() async {
    final names = <String, String?>{};
    for (final speaker in widget.transcript.speakers) {
      final typed = _fields[speaker]?.text.trim() ?? '';
      final current = widget.transcript.speakerNames[speaker] ?? '';
      if (typed != current) names[speaker] = typed.isEmpty ? null : typed;
    }
    if (names.isEmpty) return Navigator.pop(context, false);
    setState(() => _saving = true);
    final ok = await widget.apply(TranscriptEdit(speakerNames: names));
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = context.appColors.muted;
    final known = cleanParticipants([
      ...widget.call.participants,
      ...knownParticipants(ref.watch(callsProvider).value ?? const []),
    ]);
    return AlertDialog(
      title: const Text('Nommer les voix'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Les noms remplacent les libellés de Dovetail dans l’app et dans transcription.md, et '
                'rejoignent les participants. Laisser vide pour garder le libellé.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              for (final speaker in widget.transcript.speakers) ...[
                const SizedBox(height: 16),
                Builder(
                  builder: (context) {
                    final sample = _sample(speaker);
                    return Text(
                      '$speaker · ${formatTimestamp(sample.start)} « ${_excerpt(sample.text, 90)} »',
                      style: TextStyle(color: muted, fontSize: 13),
                    );
                  },
                ),
                Autocomplete<String>(
                  initialValue: TextEditingValue(text: widget.transcript.speakerNames[speaker] ?? ''),
                  optionsBuilder: (value) {
                    final q = searchKey(value.text);
                    return known.where((n) => q.isEmpty || searchKey(n).contains(q)).take(8);
                  },
                  fieldViewBuilder: (context, controller, focus, onSubmit) {
                    _fields[speaker] = controller;
                    return TextField(
                      controller: controller,
                      focusNode: focus,
                      enabled: !_saving,
                      maxLength: 80,
                      decoration: InputDecoration(labelText: 'Nom de « $speaker »', counterText: ''),
                      onSubmitted: (_) => onSubmit(),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Annuler')),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Enregistrer'),
        ),
      ],
    );
  }
}
