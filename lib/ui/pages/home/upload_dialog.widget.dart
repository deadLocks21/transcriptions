import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/application/services/participants.service.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/utils/format.dart';

/// Métadonnées avant envoi : titre, source, participants, projet Dovetail.
/// Renvoie la liste des demandes d'upload (une par fichier), ou null si annulé.
class UploadDialog extends ConsumerStatefulWidget {
  final List<MediaFile> files;

  const UploadDialog({super.key, required this.files});

  static Future<List<UploadRequest>?> show(BuildContext context, List<MediaFile> files) =>
      showDialog<List<UploadRequest>>(context: context, builder: (_) => UploadDialog(files: files));

  @override
  ConsumerState<UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends ConsumerState<UploadDialog> {
  late final TextEditingController _title;
  final _participants = TextEditingController();
  late SourceHint _source;
  String? _projectId;

  bool get _single => widget.files.length == 1;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: _single ? suggestedTitle(widget.files.first.name) : '');
    final allMeet = widget.files.every((f) => f.mimeType.startsWith('video/') && looksLikeMeetRecording(f.name));
    _source = allMeet ? SourceHint.meet : SourceHint.auto;
  }

  @override
  void dispose() {
    _title.dispose();
    _participants.dispose();
    super.dispose();
  }

  /// Projet retenu : choix explicite, sinon projet par défaut du serveur,
  /// sinon le premier projet de la liste. Toujours celui affiché dans la liste
  /// déroulante — envoyé même si l'utilisateur n'y a pas touché.
  String? _effectiveProjectId() {
    final list = ref.read(dovetailProjectsProvider).value ?? const <DovetailProject>[];
    if (list.isEmpty) return _projectId;
    bool known(String? id) => id != null && list.any((p) => p.id == id);
    if (known(_projectId)) return _projectId;
    final fallback = ref.read(serverInfoProvider).value?.defaultProjectId;
    return known(fallback) ? fallback : list.first.id;
  }

  void _submit() {
    final projectId = _effectiveProjectId();
    final participants = parseParticipants(_participants.text);
    Navigator.of(context).pop([
      for (final f in widget.files)
        UploadRequest(
          file: f,
          title: _single ? _title.text : null,
          source: _source,
          participants: participants,
          dovetailProjectId: projectId,
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(dovetailProjectsProvider);
    final info = ref.watch(serverInfoProvider).value;
    final anyVideo = widget.files.any((f) => f.mimeType.startsWith('video/'));
    final muted = context.appColors.muted;
    final total = widget.files.fold<int>(0, (sum, f) => sum + f.size);

    return AlertDialog(
      title: Text(_single ? 'Envoyer l’enregistrement' : 'Envoyer ${widget.files.length} enregistrements'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final f in widget.files)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(f.mimeType.startsWith('video/') ? Icons.videocam_outlined : Icons.mic_none),
                  title: Text(f.name, overflow: TextOverflow.ellipsis),
                  trailing: Text(formatBytes(f.size), style: TextStyle(color: muted)),
                ),
              if (!_single) Text('Total : ${formatBytes(total)}', style: TextStyle(color: muted)),
              const SizedBox(height: 12),
              if (_single) ...[
                TextField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Titre (Dovetail + dossier kDrive)'),
                ),
                const SizedBox(height: 16),
              ],
              if (anyVideo) ...[
                Text('Source de la vidéo', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 8),
                SegmentedButton<SourceHint>(
                  segments: [
                    for (final s in SourceHint.values) ButtonSegment(value: s, label: Text(sourceLabel(s))),
                  ],
                  selected: {_source},
                  onSelectionChanged: (s) => setState(() => _source = s.first),
                ),
                const SizedBox(height: 6),
                Text(
                  switch (_source) {
                    SourceHint.meet => 'Diarisation relancée à partir des images (intervenant actif + nom affiché).',
                    SourceHint.auto => 'Détection automatique : visio Meet → diarisation vidéo, sinon Dovetail.',
                    SourceHint.other => 'Transcription et diarisation laissées à Dovetail.',
                  },
                  style: TextStyle(color: muted, fontSize: 13),
                ),
                if (info != null && !info.meetDiarization)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Diarisation vidéo désactivée sur le serveur (clés AssemblyAI / Anthropic absentes).',
                      style: TextStyle(color: context.appColors.warning, fontSize: 13),
                    ),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: _participants,
                  decoration: const InputDecoration(
                    labelText: 'Participants connus (optionnel)',
                    hintText: 'Camille Martin, Bruno Diaz',
                    helperText: 'Aide à lire les noms affichés sur les tuiles Meet',
                  ),
                ),
                const SizedBox(height: 16),
              ],
              projects.when(
                data: (list) {
                  final value = _effectiveProjectId();
                  return DropdownButtonFormField<String>(
                    initialValue: value,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Projet Dovetail'),
                    items: [for (final p in list) DropdownMenuItem(value: p.id, child: Text(p.title))],
                    onChanged: (v) => setState(() => _projectId = v),
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text(
                  'Projets Dovetail indisponibles — projet par défaut du serveur utilisé.',
                  style: TextStyle(color: muted, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
        FilledButton.icon(onPressed: _submit, icon: const Icon(Icons.send), label: const Text('Envoyer')),
      ],
    );
  }
}
