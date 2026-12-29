import 'package:flutter/material.dart' hide StepState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/diarization.dart';
import 'package:transcriptions/core/domain/model/transcript.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/infrastructure/files/xfile_media_file.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/folders_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/uploads_providers.dart';
import 'package:transcriptions/infrastructure/providers/watch_providers.dart';
import 'package:transcriptions/ui/pages/call_detail/player/call_player.widget.dart';
import 'package:transcriptions/ui/pages/call_detail/review_panel.widget.dart';
import 'package:transcriptions/ui/pages/call_detail/transcript_section.widget.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/utils/format.dart';
import 'package:transcriptions/ui/widgets/drop_zone.widget.dart';
import 'package:transcriptions/ui/widgets/folder_dialogs.widget.dart';
import 'package:transcriptions/ui/widgets/participants_dialog.widget.dart';
import 'package:transcriptions/ui/widgets/rename_call_dialog.widget.dart';
import 'package:transcriptions/ui/widgets/severity_icon.widget.dart';
import 'package:transcriptions/ui/widgets/status_chip.widget.dart';
import 'package:url_launcher/url_launcher.dart';

class CallDetailPage extends ConsumerWidget {
  final String callId;

  /// Instant cité (lien de l'assistant) : réplique mise en évidence, lecteur calé dessus.
  final Duration? startAt;

  const CallDetailPage({super.key, required this.callId, this.startAt});

  Future<void> _delete(BuildContext context, WidgetRef ref, Call call) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Retirer cet appel de la liste ?'),
        content: const Text(
          'Le suivi local est supprimé. Les fichiers déjà envoyés sur kDrive et dans Dovetail ne sont pas touchés.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Retirer')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(callsRepositoryProvider).delete(call.id);
    ref.invalidate(callsProvider);
    if (context.mounted) context.pop();
  }

  /// Ordinateur : une icône par action ; mobile : un menu, pour laisser la place au titre.
  List<Widget> _actions(BuildContext context, WidgetRef ref, Call call) {
    if (!call.isOwner) {
      return [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Tooltip(
            message: 'Rangé dans un dossier partagé avec vous : lecture seule',
            child: Chip(avatar: Icon(Icons.folder_shared_outlined, size: 18), label: Text('Partagé')),
          ),
        ),
      ];
    }
    final actions = <(String, IconData, VoidCallback)>[
      ('Dossiers', Icons.folder_outlined, () => showCallFoldersDialog(context, call)),
      ('Participants', Icons.people_outline, () => showParticipantsDialog(context, call)),
      if (call.canRename) ('Renommer', Icons.edit_outlined, () => showRenameCallDialog(context, call)),
      if (call.status != CallStatus.processing)
        ('Retirer de la liste', Icons.delete_outline, () => _delete(context, ref, call)),
    ];
    if (!isCompactWidth(context)) {
      return [
        for (final (label, icon, onPressed) in actions)
          IconButton(tooltip: label, onPressed: onPressed, icon: Icon(icon)),
      ];
    }
    return [
      PopupMenuButton<VoidCallback>(
        tooltip: 'Actions',
        onSelected: (run) => run(),
        itemBuilder: (_) => [
          for (final (label, icon, onPressed) in actions)
            PopupMenuItem(value: onPressed, child: ListTile(leading: Icon(icon), title: Text('$label…'))),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(callDetailProvider(callId));
    return Scaffold(
      appBar: AppBar(
        title: Text(detail.value?.title ?? 'Appel', overflow: TextOverflow.ellipsis),
        actions: [if (detail.value case final call?) ..._actions(context, ref, call)],
      ),
      body: detail.when(
        data: (call) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              padding: const EdgeInsets.all(16),
              // La transcription doit être construite pour défiler jusqu'à la réplique citée.
              cacheExtent: startAt == null ? null : 5000,
              children: [
                _HeaderCard(call: call),
                if (CallPlayerCard.canShow(ref, call)) ...[
                  const SizedBox(height: 12),
                  CallPlayerCard(call: call, startAt: startAt),
                ],
                const SizedBox(height: 12),
                if (call.status == CallStatus.failed) ...[_FailureCard(call: call), const SizedBox(height: 12)],
                if (call.isOwner && call.status == CallStatus.awaitingUpload) ...[
                  _IncompleteUploadCard(call: call),
                  const SizedBox(height: 12),
                ],
                if (call.isOwner && call.status == CallStatus.needsReview && call.diarization != null) ...[
                  ReviewPanel(call: call, report: call.diarization!),
                  const SizedBox(height: 12),
                ],
                _StepsCard(call: call),
                if (call.diarization != null && call.status != CallStatus.needsReview) ...[
                  const SizedBox(height: 12),
                  DiarizationSummary(report: call.diarization!),
                ],
                if (call.status != CallStatus.needsReview &&
                    (call.transcript.status != TranscriptStatus.none || call.diarization != null)) ...[
                  const SizedBox(height: 12),
                  TranscriptSection(
                    call: call,
                    startAt: startAt,
                    fallback: call.diarization == null ? null : TranscriptCard(report: call.diarization!),
                  ),
                ],
              ],
            ),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erreur : $e')),
      ),
    );
  }
}

class _HeaderCard extends ConsumerWidget {
  final Call call;

  const _HeaderCard({required this.call});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tree = ref.watch(folderTreeProvider).value;
    final folders = tree?.summaryLabel(call.folderIds) ?? '';
    final muted = context.appColors.muted;
    final text = Theme.of(context).textTheme;
    final facts = <(IconData, String)>[
      (Icons.event, formatDate(call.date)),
      if (call.durationSeconds != null) (Icons.timer_outlined, formatDuration(call.durationSeconds)),
      (call.mediaKind == MediaKind.video ? Icons.videocam_outlined : Icons.mic_none, formatBytes(call.sizeBytes)),
      (Icons.route_outlined, pipelineLabel(call.pipeline)),
      if (call.participants.isNotEmpty) (Icons.people_outline, call.participants.join(', ')),
      if (folders.isNotEmpty) (Icons.folder_outlined, folders),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(call.title, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                ),
                StatusChip(status: call.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(call.originalFilename, style: TextStyle(color: muted)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                for (final (icon, label) in facts)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 16, color: muted),
                      const SizedBox(width: 4),
                      Flexible(child: Text(label)), // long (dossiers, participants) : revient à la ligne
                    ],
                  ),
              ],
            ),
            if (call.dovetailUrl != null || call.kdriveUrl != null || call.kdriveFolderPath != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (call.dovetailUrl != null)
                    OutlinedButton.icon(
                      onPressed: () => launchUrl(Uri.parse(call.dovetailUrl!)),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('Ouvrir dans Dovetail'),
                    ),
                  if (call.kdriveUrl != null)
                    OutlinedButton.icon(
                      onPressed: () => launchUrl(Uri.parse(call.kdriveUrl!)),
                      icon: const Icon(Icons.cloud_outlined, size: 18),
                      label: const Text('Dossier kDrive'),
                    )
                  else if (call.kdriveFolderPath != null)
                    Chip(avatar: const Icon(Icons.cloud_outlined, size: 18), label: Text(call.kdriveFolderPath!)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Fichier jamais reçu en entier par le serveur : on peut le renvoyer (même
/// fichier, même taille) sans recréer l'appel.
class _IncompleteUploadCard extends ConsumerStatefulWidget {
  final Call call;

  const _IncompleteUploadCard({required this.call});

  @override
  ConsumerState<_IncompleteUploadCard> createState() => _IncompleteUploadCardState();
}

class _IncompleteUploadCardState extends ConsumerState<_IncompleteUploadCard> {
  /// Fichier d'origine retrouvé dans un dossier suivi : renvoi en un clic.
  late final Future<PendingRecording?> _watched = ref
      .read(folderWatchProvider.notifier)
      .findRecording(widget.call.originalFilename, widget.call.sizeBytes)
      .catchError((Object _) => null);

  Call get call => widget.call;

  Future<void> _resendWatched(PendingRecording found) =>
      ref.read(uploadsControllerProvider.notifier).resend(call, found.file);

  Future<void> _pickAndResend() async {
    final picked = await pickMediaFiles(allowMultiple: false);
    if (picked.isEmpty) return;
    final file = await XFileMediaFile.from(picked.single);
    if (file.size != call.sizeBytes) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Ce n’est pas le même fichier (${formatBytes(file.size)} au lieu de ${formatBytes(call.sizeBytes)}). '
            'Choisissez « ${call.originalFilename} ».',
          ),
        ),
      );
      return;
    }
    await ref.read(uploadsControllerProvider.notifier).resend(call, file);
  }

  @override
  Widget build(BuildContext context) {
    final task = ref.watch(uploadsControllerProvider).where((t) => t.callId == call.id).lastOrNull;
    final muted = context.appColors.muted;
    if (task != null && task.phase == UploadPhase.uploading) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.cloud_upload_outlined),
          title: Text('Envoi en cours… ${(task.fraction * 100).round()} %'),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(value: task.fraction),
          ),
        ),
      );
    }
    final failed = task?.phase == UploadPhase.failed ? task!.error : null;
    return FutureBuilder<PendingRecording?>(
      future: _watched,
      builder: (context, snapshot) {
        final found = snapshot.data;
        return Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ListTile(
                  leading: Icon(Icons.cloud_off, color: muted),
                  title: const Text('Le fichier n’a pas été reçu en entier'),
                  subtitle: Text(
                    failed != null
                        ? 'Nouvel échec : $failed'
                        : found != null
                        ? '« ${call.originalFilename} » est toujours dans ${found.folder.label} : il peut être renvoyé tel quel.'
                        : 'Renvoyez « ${call.originalFilename} » (${formatBytes(call.sizeBytes)}) pour lancer le traitement.',
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    if (found != null)
                      FilledButton.icon(
                        key: const Key('resendWatchedButton'),
                        onPressed: () => _resendWatched(found),
                        icon: const Icon(Icons.replay),
                        label: const Text('Relancer l’envoi'),
                      ),
                    if (found != null)
                      OutlinedButton(
                        key: const Key('resendFileButton'),
                        onPressed: _pickAndResend,
                        child: const Text('Choisir un autre fichier'),
                      )
                    else
                      FilledButton.tonal(
                        key: const Key('resendFileButton'),
                        onPressed: _pickAndResend,
                        child: const Text('Renvoyer le fichier'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FailureCard extends ConsumerWidget {
  final Call call;

  const _FailureCard({required this.call});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final danger = context.appColors.danger;
    return Card(
      color: danger.withValues(alpha: 0.08),
      child: ListTile(
        leading: Icon(Icons.error_outline, color: danger),
        title: const Text('Le traitement a échoué'),
        subtitle: Text(call.error ?? 'Erreur inconnue'),
        trailing: !call.isOwner
            ? null
            : FilledButton.tonal(
                onPressed: () async {
                  await ref.read(callsRepositoryProvider).retry(call.id);
                  ref.invalidate(callDetailProvider(call.id));
                  ref.invalidate(callsProvider);
                },
                child: const Text('Relancer'),
              ),
      ),
    );
  }
}

class _StepsCard extends StatelessWidget {
  final Call call;

  const _StepsCard({required this.call});

  /// La note date de l'exécution de l'étape : certaines sont dépassées depuis
  /// (dossier renommé, transcription récupérée).
  String? _currentNote(CallStep step, StepState state) {
    if (state.status != StepStatus.done) return state.note;
    return switch (step) {
      CallStep.kdrive when call.kdriveFolderPath != null => call.kdriveFolderPath,
      CallStep.dovetail when call.pipeline == Pipeline.standard && call.transcript.status == TranscriptStatus.ready =>
        'importé — transcription récupérée',
      _ => state.note,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final steps = CallStep.values.where((s) {
      // Étapes Meet masquées tant que le pipeline n'est pas connu / pour l'import standard.
      if (call.stepState(s).status == StepStatus.failed) return true;
      return switch (call.pipeline) {
        Pipeline.import => const {CallStep.download, CallStep.probe, CallStep.kdrive, CallStep.sidecars}.contains(s),
        Pipeline.meet => s != CallStep.download,
        _ => const {CallStep.probe, CallStep.kdrive, CallStep.dovetail}.contains(s),
      };
    });
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            for (final step in steps)
              Builder(
                builder: (context) {
                  final state = call.stepState(step);
                  final (icon, color) = switch (state.status) {
                    StepStatus.done => (Icons.check_circle, colors.success),
                    StepStatus.running => (Icons.autorenew, colors.info),
                    StepStatus.failed => (Icons.error, colors.danger),
                    StepStatus.skipped => (Icons.remove_circle_outline, colors.muted),
                    StepStatus.pending => (Icons.radio_button_unchecked, colors.muted),
                  };
                  final detail = state.error ?? _currentNote(step, state);
                  return ListTile(
                    dense: true,
                    leading: state.status == StepStatus.running
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5, value: state.fraction),
                          )
                        : Icon(icon, color: color, size: 20),
                    title: Text(stepLabel(step)),
                    subtitle: detail == null && state.fraction == null
                        ? null
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (detail != null)
                                Text(
                                  detail,
                                  style: TextStyle(color: state.error != null ? colors.danger : colors.muted),
                                ),
                              if (state.status == StepStatus.running && state.fraction != null) ...[
                                const SizedBox(height: 4),
                                LinearProgressIndicator(value: state.fraction),
                              ],
                            ],
                          ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Intervenants identifiés + incohérences relevées.
class DiarizationSummary extends StatelessWidget {
  final DiarizationReport report;

  const DiarizationSummary({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = Theme.of(context).textTheme;
    final fixed = report.issues.where((i) => i.code == 'utterance_mismatch' && i.severity == Severity.info).length;
    final visible = report.issues.where((i) => !(i.code == 'utterance_mismatch' && i.severity == Severity.info));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Diarisation audio + vidéo', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              '${report.stats.usableObservations} images exploitables sur ${report.stats.observations} · '
              'couverture ${percent(report.stats.coverage)} · ${report.stats.overrides} énoncé(s) ré-attribué(s)',
              style: TextStyle(color: colors.muted),
            ),
            const SizedBox(height: 12),
            for (final m in report.mapping)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    CircleAvatar(radius: 14, child: Text(m.speaker, style: const TextStyle(fontSize: 13))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        m.name ?? 'Intervenant ${m.speaker}',
                        style: TextStyle(fontWeight: FontWeight.w600, color: m.name == null ? colors.warning : null),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        '${formatDuration(m.speakingSeconds)} · ${m.observations} img · '
                        '${m.source == MappingSource.visual ? percent(m.share) : mappingSourceLabel(m.source)}',
                        textAlign: TextAlign.end,
                        style: TextStyle(color: colors.muted, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            if (visible.isNotEmpty || fixed > 0) ...[
              const Divider(height: 24),
              for (final issue in visible)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SeverityIcon(severity: issue.severity),
                      const SizedBox(width: 10),
                      Expanded(child: Text(issue.message)),
                    ],
                  ),
                ),
              if (fixed > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      const SeverityIcon(severity: Severity.info),
                      const SizedBox(width: 10),
                      Expanded(child: Text('$fixed énoncé(s) ré-attribué(s) d’après l’image (marqués ◆).')),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Aperçu de la transcription diarisée.
class TranscriptCard extends StatefulWidget {
  final DiarizationReport report;

  const TranscriptCard({super.key, required this.report});

  @override
  State<TranscriptCard> createState() => _TranscriptCardState();
}

class _TranscriptCardState extends State<TranscriptCard> {
  static const _preview = 40;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final utterances = widget.report.utterances;
    final shown = _all ? utterances : utterances.take(_preview).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Transcription',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            for (final u in shown)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 56,
                      child: Text(formatTimestamp(u.start), style: TextStyle(color: colors.muted, fontSize: 13)),
                    ),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: u.speaker,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: u.source == UtteranceSource.audioOnly ? colors.warning : null,
                              ),
                            ),
                            if (u.source == UtteranceSource.visualOverride)
                              TextSpan(
                                text: ' ◆',
                                style: TextStyle(color: colors.info),
                                semanticsLabel: 'ré-attribué d’après l’image',
                              ),
                            TextSpan(text: '  ${u.text}'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (!_all && utterances.length > _preview)
              TextButton(
                onPressed: () => setState(() => _all = true),
                child: Text('Afficher les ${utterances.length} énoncés'),
              ),
          ],
        ),
      ),
    );
  }
}
