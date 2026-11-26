import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transcriptions/core/application/services/folders.service.dart';
import 'package:transcriptions/core/application/services/participants.service.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/infrastructure/files/xfile_media_file.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/folders_providers.dart';
import 'package:transcriptions/infrastructure/providers/uploads_providers.dart';
import 'package:transcriptions/ui/pages/home/dovetail_import_dialog.widget.dart';
import 'package:transcriptions/ui/pages/home/upload_dialog.widget.dart';
import 'package:transcriptions/ui/router/app_router.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/utils/format.dart';
import 'package:transcriptions/ui/widgets/drop_zone.widget.dart';
import 'package:transcriptions/ui/widgets/folder_dialogs.widget.dart';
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

/// Filtre « Non rangés » : appels sans aucun dossier.
const _unsorted = '__unsorted__';

/// Liste des appels avec recherche (titre, participant, dossier, nom de fichier)
/// et filtre par dossier (sous-dossiers compris).
class _CallsSection extends ConsumerStatefulWidget {
  final AsyncValue<List<Call>> calls;
  final VoidCallback onRetry;

  const _CallsSection({required this.calls, required this.onRetry});

  @override
  ConsumerState<_CallsSection> createState() => _CallsSectionState();
}

class _CallsSectionState extends ConsumerState<_CallsSection> {
  final _search = TextEditingController();

  /// null : tous ; [_unsorted] : sans dossier ; sinon l'id du dossier.
  String? _folder;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _message(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: context.appColors.muted)),
      );

  bool _inFilter(Call call, FolderTree tree) => switch (_folder) {
        null => true,
        _unsorted => tree.resolve(call.folderIds).isEmpty,
        final id => tree.contains(id, call),
      };

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim();
    final tree = ref.watch(folderTreeProvider).value ?? FolderTree(const []);
    // Dossier supprimé entre-temps : retour à « Tous ».
    if (_folder != null && _folder != _unsorted && !tree.byId.containsKey(_folder)) _folder = null;
    final filterLabel = switch (_folder) {
      null => null,
      _unsorted => 'Non rangés',
      final id => tree.pathLabel(id),
    };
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
                  hintText: 'Rechercher un titre, un participant, un dossier',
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
            if (!tree.isEmpty) ...[
              const SizedBox(width: 8),
              _FolderFilter(
                tree: tree,
                selected: _folder,
                label: filterLabel,
                calls: widget.calls.value ?? const [],
                onSelected: (id) => setState(() => _folder = id),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        widget.calls.when(
          data: (all) {
            if (all.isEmpty) return _message('Aucun appel pour l’instant.');
            final list = all
                .where((c) => _inFilter(c, tree) && callMatches(c, query, folderNames: tree.namesOf(c)))
                .toList();
            if (list.isEmpty) {
              return _message(switch ((query.isEmpty, filterLabel)) {
                (true, final folder?) => 'Aucun appel dans « $folder ».',
                (false, final folder?) => 'Aucun appel dans « $folder » ne correspond à « $query ».',
                _ => 'Aucun appel ne correspond à « $query ».',
              });
            }
            return Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < list.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _CallTile(call: list[i], tree: tree),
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

/// Bouton de filtre par dossier : tous, non rangés, ou un dossier (avec ses sous-dossiers).
class _FolderFilter extends StatelessWidget {
  final FolderTree tree;
  final String? selected;
  final String? label;
  final List<Call> calls;
  final ValueChanged<String?> onSelected;

  const _FolderFilter({
    required this.tree,
    required this.selected,
    required this.label,
    required this.calls,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final muted = context.appColors.muted;
    PopupMenuItem<String?> item(String value, String text, {int depth = 0, int? count, IconData? icon}) {
      final current = (value == '' ? null : value) == selected;
      return PopupMenuItem<String?>(
        value: value,
        child: Padding(
          padding: EdgeInsets.only(left: depth * 16.0),
          child: Row(
            children: [
              Icon(icon ?? Icons.folder_outlined, size: 18, color: current ? null : muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(fontWeight: current ? FontWeight.w700 : null),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (count != null) Text('  $count', style: TextStyle(color: muted)),
            ],
          ),
        ),
      );
    }

    return PopupMenuButton<String?>(
      tooltip: 'Filtrer par dossier',
      // « Tous » passe par '' : une valeur null n'appelle pas `onSelected`.
      onSelected: (v) => onSelected(v == '' ? null : v),
      itemBuilder: (_) => [
        item('', 'Tous les dossiers', icon: Icons.all_inbox_outlined),
        item(
          _unsorted,
          'Non rangés',
          icon: Icons.inbox_outlined,
          count: calls.where((c) => tree.resolve(c.folderIds).isEmpty).length,
        ),
        const PopupMenuDivider(),
        for (final (folder, depth) in tree.flatten())
          item(folder.id, folder.name, depth: depth, count: tree.callCount(folder.id, calls)),
      ],
      child: Chip(
        avatar: Icon(selected == null ? Icons.filter_list : Icons.folder, size: 18),
        label: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: Text(label ?? 'Tous les dossiers', overflow: TextOverflow.ellipsis),
        ),
        onDeleted: selected == null ? null : () => onSelected(null),
        deleteButtonTooltipMessage: 'Retirer le filtre',
      ),
    );
  }
}

enum _CallAction { rename, participants, folders }

class _CallTile extends StatelessWidget {
  final Call call;
  final FolderTree tree;

  const _CallTile({required this.call, required this.tree});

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
    final folders = tree.resolve(call.folderIds).map((f) => tree.pathLabel(f.id)).toList();
    Widget line(IconData icon, String text) => Row(
          children: [
            Icon(icon, size: 14, color: muted),
            const SizedBox(width: 4),
            Expanded(
              child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted)),
            ),
          ],
        );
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
          if (call.participants.isNotEmpty) line(Icons.people_outline, call.participants.join(', ')),
          if (folders.isNotEmpty) line(Icons.folder_outlined, folders.join(' · ')),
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
              _CallAction.folders => showCallFoldersDialog(context, call),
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
              const PopupMenuItem(
                value: _CallAction.folders,
                child: ListTile(leading: Icon(Icons.folder_outlined), title: Text('Dossiers…')),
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
