import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transcriptions/core/application/services/participants.service.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/infrastructure/files/xfile_media_file.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/uploads_providers.dart';
import 'package:transcriptions/ui/pages/home/dovetail_import_dialog.widget.dart';
import 'package:transcriptions/ui/pages/home/upload_dialog.widget.dart';
import 'package:transcriptions/ui/router/app_router.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/utils/format.dart';
import 'package:transcriptions/ui/widgets/drop_zone.widget.dart';
import 'package:transcriptions/ui/widgets/participants_dialog.widget.dart';
import 'package:transcriptions/ui/widgets/rename_call_dialog.widget.dart';
import 'package:transcriptions/ui/widgets/status_chip.widget.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  Future<void> _onFiles(BuildContext context, WidgetRef ref, List<XFile> files) async {
    final media = await Future.wait(files.map(XFileMediaFile.from));
    if (!context.mounted) return;
    final requests = await UploadDialog.show(context, media);
    if (requests == null) return;
    final uploads = ref.read(uploadsControllerProvider.notifier);
    for (final r in requests) {
      // Envois séquentiels : un gros fichier à la fois sature déjà le lien.
      await uploads.start(r);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calls = ref.watch(callsProvider);
    final uploads = ref.watch(uploadsControllerProvider);
    final info = ref.watch(serverInfoProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transcriptions'),
        actions: [
          if (info?.fakeIntegrations ?? false)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Chip(label: Text('Mode démo'), visualDensity: VisualDensity.compact),
            ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () => ref.invalidate(callsProvider),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Réglages',
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: RefreshIndicator(
            onRefresh: () => ref.refresh(callsProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropZone(
                  onFiles: (files) => _onFiles(context, ref, files),
                  hint: info == null
                      ? null
                      : info.meetDiarization
                          ? 'Archivé sur kDrive, envoyé dans Dovetail — vidéos Meet re-diarisées à l’image'
                          : 'Archivé sur kDrive, envoyé dans Dovetail',
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => showDovetailImportDialog(context),
                    icon: const Icon(Icons.link),
                    label: const Text('Importer depuis Dovetail'),
                  ),
                ),
                for (final task in uploads) ...[const SizedBox(height: 12), _UploadTile(task: task)],
                const SizedBox(height: 24),
                _CallsSection(calls: calls, onRetry: () => ref.invalidate(callsProvider)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Liste des appels avec recherche par titre, participant ou nom de fichier.
class _CallsSection extends StatefulWidget {
  final AsyncValue<List<Call>> calls;
  final VoidCallback onRetry;

  const _CallsSection({required this.calls, required this.onRetry});

  @override
  State<_CallsSection> createState() => _CallsSectionState();
}

class _CallsSectionState extends State<_CallsSection> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _message(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: context.appColors.muted)),
      );

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Appels', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(width: 16),
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  hintText: 'Rechercher un titre ou un participant',
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Effacer la recherche',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(_search.clear),
                        ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        widget.calls.when(
          data: (all) {
            if (all.isEmpty) return _message('Aucun appel pour l’instant.');
            final list = all.where((c) => callMatches(c, query)).toList();
            if (list.isEmpty) return _message('Aucun appel ne correspond à « $query ».');
            return Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < list.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _CallTile(call: list[i]),
                  ],
                ],
              ),
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => _ErrorCard(message: e.toString(), onRetry: widget.onRetry),
        ),
      ],
    );
  }
}

enum _CallAction { rename, participants }

class _CallTile extends StatelessWidget {
  final Call call;

  const _CallTile({required this.call});

  @override
  Widget build(BuildContext context) {
    final muted = context.appColors.muted;
    final step = call.currentStep;
    final subtitle = [
      formatDate(call.date),
      if (call.durationSeconds != null) formatDuration(call.durationSeconds),
      formatBytes(call.sizeBytes),
      if (call.status == CallStatus.processing && step != null) stepLabel(step),
    ].join(' · ');
    return ListTile(
      onTap: () => context.push(AppRoutes.call(call.id)),
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
        child: Icon(call.mediaKind == MediaKind.video ? Icons.videocam_outlined : Icons.mic_none),
      ),
      title: Text(call.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(subtitle, style: TextStyle(color: muted)),
          if (call.participants.isNotEmpty)
            Row(
              children: [
                Icon(Icons.people_outline, size: 14, color: muted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    call.participants.join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: muted),
                  ),
                ),
              ],
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (call.pipeline == Pipeline.meet)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Tooltip(
                message: 'Diarisation vidéo Meet',
                child: Icon(Icons.groups_outlined, size: 20, color: muted),
              ),
            ),
          StatusChip(status: call.status),
          // `onSelected` (et non `onTap`) : le dialogue s'ouvre après la fermeture du menu.
          PopupMenuButton<_CallAction>(
            tooltip: 'Actions',
            onSelected: (action) => switch (action) {
              _CallAction.rename => showRenameCallDialog(context, call),
              _CallAction.participants => showParticipantsDialog(context, call),
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _CallAction.rename,
                enabled: call.canRename,
                child: const ListTile(leading: Icon(Icons.edit_outlined), title: Text('Renommer…')),
              ),
              const PopupMenuItem(
                value: _CallAction.participants,
                child: ListTile(leading: Icon(Icons.people_outline), title: Text('Participants…')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UploadTile extends ConsumerWidget {
  final UploadTask task;

  const _UploadTile({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final failed = task.phase == UploadPhase.failed;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Icon(
              failed ? Icons.error_outline : (task.phase == UploadPhase.done ? Icons.check_circle : Icons.upload),
              color: failed ? colors.danger : (task.phase == UploadPhase.done ? colors.success : null),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(task.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 6),
                  if (failed)
                    Text(task.error ?? 'Échec de l’envoi', style: TextStyle(color: colors.danger, fontSize: 13))
                  else ...[
                    LinearProgressIndicator(value: task.fraction),
                    const SizedBox(height: 4),
                    Text(
                      '${formatBytes(task.sent)} / ${formatBytes(task.total)}',
                      style: TextStyle(color: colors.muted, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            if (failed)
              IconButton(
                tooltip: 'Masquer',
                onPressed: () => ref.read(uploadsControllerProvider.notifier).dismiss(task.localId),
                icon: const Icon(Icons.close),
              ),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(Icons.cloud_off, color: context.appColors.danger),
          title: const Text('Impossible de joindre le serveur'),
          subtitle: Text(message),
          trailing: TextButton(onPressed: onRetry, child: const Text('Réessayer')),
        ),
      );
}
