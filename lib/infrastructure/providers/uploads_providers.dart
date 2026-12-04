import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/application/usecases/upload_call.usecase.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';

part 'uploads_providers.g.dart';

/// Envois en cours (barres de progression de l'écran d'accueil).
@Riverpod(keepAlive: true)
class UploadsController extends _$UploadsController {
  int _seq = 0;

  @override
  List<UploadTask> build() => const [];

  Future<void> start(UploadRequest request) {
    final useCase = UploadCallUseCase(ref.read(callsRepositoryProvider));
    return _run(
      request.file,
      (localId, onProgress) => useCase.call(
        request,
        onCreated: (id) {
          _update(localId, (t) => t.copyWith(callId: id));
          ref.invalidate(callsProvider);
        },
        onProgress: onProgress,
      ),
    );
  }

  /// Renvoie le fichier d'un appel resté en « Envoi incomplet ».
  Future<void> resend(Call call, MediaFile file) {
    final useCase = UploadCallUseCase(ref.read(callsRepositoryProvider));
    return _run(file, callId: call.id, (_, onProgress) => useCase.resend(call, file, onProgress: onProgress));
  }

  /// Envoi suivi par une tâche (barre de progression), quel que soit son point de départ.
  Future<void> _run(
    MediaFile file,
    Future<Call> Function(String localId, void Function(int sent, int total) onProgress) send, {
    String? callId,
  }) async {
    final localId = 'up-${++_seq}';
    state = [
      ...state,
      UploadTask(
        localId: localId,
        fileName: file.name,
        sent: 0,
        total: file.size,
        phase: UploadPhase.uploading,
        callId: callId,
      ),
    ];
    var lastPercent = -1;
    try {
      await send(localId, (sent, total) {
        final percent = total > 0 ? sent * 100 ~/ total : 0;
        if (percent == lastPercent) return;
        lastPercent = percent;
        _update(localId, (t) => t.copyWith(sent: sent));
      });
      _update(localId, (t) => t.copyWith(sent: t.total, phase: UploadPhase.done));
      _refreshCall(callId);
      await Future<void>.delayed(const Duration(seconds: 2));
      dismiss(localId);
    } catch (e) {
      _update(localId, (t) => t.copyWith(phase: UploadPhase.failed, error: e.toString()));
      _refreshCall(callId);
    }
  }

  void _refreshCall(String? callId) {
    if (!ref.mounted) return;
    ref.invalidate(callsProvider);
    if (callId != null) ref.invalidate(callDetailProvider(callId));
  }

  void dismiss(String localId) => state = [
        for (final t in state)
          if (t.localId != localId) t,
      ];

  void _update(String localId, UploadTask Function(UploadTask) change) {
    if (!ref.mounted) return;
    state = [for (final t in state) t.localId == localId ? change(t) : t];
  }
}
