import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';

/// Déclare l'appel puis envoie le fichier en flux. Le serveur prend ensuite
/// le relais (kDrive, Dovetail, diarisation) : l'app n'a plus qu'à suivre.
class UploadCallUseCase {
  final CallsRepository _repository;

  const UploadCallUseCase(this._repository);

  Future<Call> call(
    UploadRequest request, {
    void Function(String callId)? onCreated,
    void Function(int sent, int total)? onProgress,
  }) async {
    final created = await _repository.create(request);
    onCreated?.call(created.id);
    return request.file.withAccess(
      () => _repository.uploadFile(created.id, request.file, onProgress: onProgress),
    );
  }
}
