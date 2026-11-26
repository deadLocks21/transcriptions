import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/infrastructure/providers/uploads_providers.dart';
import 'package:transcriptions/infrastructure/providers/watch_providers.dart';
import 'package:transcriptions/ui/pages/home/upload_dialog.widget.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';

/// Nouveaux enregistrements des dossiers suivis, proposés à l'import. Relance
/// un passage quand l'app revient au premier plan.
class WatchBanner extends ConsumerStatefulWidget {
  const WatchBanner({super.key});

  @override
  ConsumerState<WatchBanner> createState() => _WatchBannerState();
}

class _WatchBannerState extends ConsumerState<WatchBanner> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => ref.read(folderWatchProvider.notifier).scan());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _import(List<PendingRecording> pending) async {
    final requests = await UploadDialog.show(context, [for (final p in pending) p.file]);
    if (requests == null) return;
    final sent = pending.where((p) => requests.any((r) => identical(r.file, p.file)));
    await ref.read(folderWatchProvider.notifier).markHandled(sent);
    final uploads = ref.read(uploadsControllerProvider.notifier);
    for (final r in requests) {
      await uploads.start(r); // un fichier à la fois, comme pour le glisser-déposer
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(folderWatchProvider).value?.pending ?? const [];
    if (pending.isEmpty) return const SizedBox.shrink();
    final colors = context.appColors;
    final scheme = Theme.of(context).colorScheme;
    final names = pending.map((p) => p.recording.name).toList();
    final title = pending.length == 1
        ? 'Nouvel enregistrement dans ${pending.first.folder.label}'
        : '${pending.length} nouveaux enregistrements dans vos dossiers suivis';
    return Card(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.fiber_new_outlined, color: scheme.onSecondaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onSecondaryContainer),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: Text(
                names.length <= 3 ? names.join(' · ') : '${names.take(3).join(' · ')} · +${names.length - 3}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.muted),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => ref.read(folderWatchProvider.notifier).markHandled(pending),
                    child: const Text('Ignorer'),
                  ),
                  FilledButton(onPressed: () => _import(pending), child: const Text('Importer…')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
