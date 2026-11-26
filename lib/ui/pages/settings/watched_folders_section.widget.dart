import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/infrastructure/providers/watch_providers.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';

/// Dossiers de l'appareil dont les nouveaux enregistrements sont proposés à l'import.
class WatchedFoldersSection extends ConsumerWidget {
  const WatchedFoldersSection({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    try {
      final added = await ref.read(folderWatchProvider.notifier).addFolder();
      if (added && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dossier suivi : les prochains enregistrements y seront proposés')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Dossier inaccessible : $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(recordingSourceProvider).supported) return const SizedBox.shrink();
    final state = ref.watch(folderWatchProvider).value ?? const WatchState();
    final colors = context.appColors;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Dossiers suivis', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            TextButton.icon(
              onPressed: () => _add(context, ref),
              icon: const Icon(Icons.create_new_folder_outlined),
              label: const Text('Suivre un dossier'),
            ),
          ],
        ),
        Text(
          'Les nouveaux enregistrements de ces dossiers sont proposés à l’import sur l’accueil, quand l’app est '
          'ouverte. Rien n’est envoyé sans votre confirmation ; les fichiers déjà présents sont ignorés.',
          style: TextStyle(color: colors.muted),
        ),
        const SizedBox(height: 8),
        if (state.folders.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('Aucun dossier suivi.', style: TextStyle(color: colors.muted)),
          ),
        for (final folder in state.folders)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              state.errors.containsKey(folder.id) ? Icons.folder_off_outlined : Icons.folder_open_outlined,
              color: state.errors.containsKey(folder.id) ? colors.danger : null,
            ),
            title: Text(folder.label, overflow: TextOverflow.ellipsis),
            subtitle: state.errors.containsKey(folder.id)
                ? Text(
                    'Accès perdu : retirez puis suivez à nouveau ce dossier.',
                    style: TextStyle(color: colors.danger),
                  )
                : null,
            trailing: IconButton(
              tooltip: 'Ne plus suivre ${folder.label}',
              icon: const Icon(Icons.close),
              onPressed: () => ref.read(folderWatchProvider.notifier).removeFolder(folder.id),
            ),
          ),
      ],
    );
  }
}
