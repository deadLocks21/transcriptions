import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/application/usecases/upload_call.usecase.dart';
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

  Future<void> start(UploadRequest request) async {
    final localId = 'up-${++_seq}';
    state = [
      ...state,
      UploadTask(
        localId: localId,
        fileName: request.file.name,
        sent: 0,
        total: request.file.size,
        phase: UploadPhase.uploading,
      ),
    ];
    var lastPercent = -1;
    try {
      await UploadCallUseCase(ref.read(callsRepositoryProvider)).call(
        request,
        onCreated: (id) {
          _update(localId, (t) => t.copyWith(callId: id));
          ref.invalidate(callsProvider);
        },
        onProgress: (sent, total) {
          final percent = total > 0 ? sent * 100 ~/ total : 0;
          if (percent == lastPercent) return;
          lastPercent = percent;
          _update(localId, (t) => t.copyWith(sent: sent));
        },
      );
      _update(localId, (t) => t.copyWith(sent: t.total, phase: UploadPhase.done));
      ref.invalidate(callsProvider);
      await Future<void>.delayed(const Duration(seconds: 2));
      dismiss(localId);
    } catch (e) {
      _update(localId, (t) => t.copyWith(phase: UploadPhase.failed, error: e.toString()));
      ref.invalidate(callsProvider);
    }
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
