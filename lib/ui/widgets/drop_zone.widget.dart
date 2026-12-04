import 'package:cross_file/cross_file.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:transcriptions/infrastructure/files/xfile_media_file.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';

/// Sélecteur de fichiers audio/vidéo ; liste vide si l'utilisateur annule.
Future<List<XFile>> pickMediaFiles({bool allowMultiple = true}) async {
  final result = await FilePicker.platform.pickFiles(
    allowMultiple: allowMultiple,
    type: FileType.custom,
    allowedExtensions: mediaExtensions,
    // Web : octets en mémoire ; ailleurs : lecture en flux depuis le chemin.
    withData: kIsWeb,
  );
  if (result == null) return const [];
  return <XFile>[
    for (final f in result.files)
      if (kIsWeb && f.bytes != null)
        XFile.fromData(f.bytes!, name: f.name, length: f.size, mimeType: mimeTypeFor(f.name))
      else if (f.path != null)
        XFile(f.path!, name: f.name, length: f.size, mimeType: mimeTypeFor(f.name)),
  ];
}

/// Zone de dépôt (glisser-déposer) + bouton de sélection de fichiers.
class DropZone extends StatefulWidget {
  final void Function(List<XFile> files) onFiles;
  final String? hint;

  const DropZone({super.key, required this.onFiles, this.hint});

  @override
  State<DropZone> createState() => _DropZoneState();
}

class _DropZoneState extends State<DropZone> {
  bool _hovering = false;

  Future<void> _pick() async {
    final files = await pickMediaFiles();
    if (files.isNotEmpty) widget.onFiles(files);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = context.appColors;
    return DropTarget(
      onDragEntered: (_) => setState(() => _hovering = true),
      onDragExited: (_) => setState(() => _hovering = false),
      onDragDone: (detail) {
        setState(() => _hovering = false);
        final files = detail.files.where((f) => isMediaFileName(f.name)).toList();
        if (files.isNotEmpty) widget.onFiles(files);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: BoxDecoration(
          color: _hovering ? scheme.primaryContainer : colors.dropZone,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _hovering ? scheme.primary : scheme.outlineVariant, width: _hovering ? 2 : 1),
        ),
        child: Column(
          children: [
            Icon(Icons.cloud_upload_outlined, size: 44, color: scheme.primary),
            const SizedBox(height: 12),
            Text(
              'Déposez vos enregistrements d’appels ici',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              widget.hint ?? 'Audio ou vidéo (mp3, m4a, wav, mp4, mov, webm…)',
              style: TextStyle(color: colors.muted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _pick,
              icon: const Icon(Icons.folder_open),
              label: const Text('Choisir des fichiers'),
            ),
          ],
        ),
      ),
    );
  }
}
