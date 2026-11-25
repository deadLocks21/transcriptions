import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';

class UploadRequest {
  final MediaFile file;
  final String? title;
  final SourceHint source;
  final List<String> participants;
  final String? dovetailProjectId;

  const UploadRequest({
    required this.file,
    this.title,
    this.source = SourceHint.auto,
    this.participants = const [],
    this.dovetailProjectId,
  });
}

enum UploadPhase { uploading, done, failed }

/// Envoi en cours côté app (avant que le serveur ne prenne le relais).
class UploadTask {
  final String localId;
  final String fileName;
  final int sent;
  final int total;
  final UploadPhase phase;
  final String? error;
  final String? callId;

  const UploadTask({
    required this.localId,
    required this.fileName,
    required this.sent,
    required this.total,
    required this.phase,
    this.error,
    this.callId,
  });

  double get fraction => total > 0 ? (sent / total).clamp(0, 1).toDouble() : 0;

  UploadTask copyWith({int? sent, UploadPhase? phase, String? error, String? callId}) => UploadTask(
        localId: localId,
        fileName: fileName,
        sent: sent ?? this.sent,
        total: total,
        phase: phase ?? this.phase,
        error: error ?? this.error,
        callId: callId ?? this.callId,
      );
}
