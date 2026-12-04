import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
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
    return request.file.withAccess(() => _repository.uploadFile(created.id, request.file, onProgress: onProgress));
  }

  /// Renvoie le fichier d'un appel déclaré dont l'envoi n'a pas abouti. Le
  /// serveur exige exactement la taille déclarée : on vérifie avant d'envoyer.
  Future<Call> resend(Call call, MediaFile file, {void Function(int sent, int total)? onProgress}) {
    if (call.status != CallStatus.awaitingUpload) {
      throw const ResendException('Cet appel a déjà reçu son fichier.');
    }
    if (file.size != call.sizeBytes) {
      throw ResendException(
        'Ce fichier ne correspond pas à l’appel : ${file.size} octets au lieu de ${call.sizeBytes} '
        '(fichier attendu : ${call.originalFilename}).',
      );
    }
    return file.withAccess(() => _repository.uploadFile(call.id, file, onProgress: onProgress));
  }
}

class ResendException implements Exception {
  final String message;

  const ResendException(this.message);

  @override
  String toString() => message;
}
