import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:transcriptions/core/domain/services/file_saver.dart';

/// Dialogue « Enregistrer sous » natif ; file_picker écrit les octets lui-même
/// (macOS : droit `files.user-selected.read-write` requis).
class FilePickerSaver implements FileSaver {
  @override
  Future<String?> save(String fileName, Uint8List bytes, {required String extension}) => FilePicker.platform.saveFile(
    fileName: fileName,
    bytes: bytes,
    type: FileType.custom,
    allowedExtensions: [extension],
  );
}
