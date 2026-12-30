import 'package:dio/dio.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/diarization.dart';
import 'package:transcriptions/core/domain/model/media_file.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/model/transcript.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/infrastructure/api/json_mappers.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';

class DioCallsRepository implements CallsRepository {
  final Dio _dio;

  DioCallsRepository(this._dio);

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } catch (e) {
      throw toApiException(e);
    }
  }

  Map<String, dynamic> _json(Response<dynamic> res) => (res.data as Map).cast<String, dynamic>();

  @override
  Future<List<Call>> list() => _guard(() async {
        final res = await _dio.get<dynamic>('/calls');
        return ((_json(res)['calls'] as List?) ?? const [])
            .map((e) => callFromJson((e as Map).cast<String, dynamic>()))
            .toList();
      });

  @override
  Future<Call> get(String id) => _guard(() async => callFromJson(_json(await _dio.get<dynamic>('/calls/$id'))));

  @override
  Future<Call> create(UploadRequest request) => _guard(() async {
        final res = await _dio.post<dynamic>('/calls', data: {
          'filename': request.file.name,
          'content_type': request.file.mimeType,
          'size_bytes': request.file.size,
          if (request.title != null && request.title!.trim().isNotEmpty) 'title': request.title!.trim(),
          'source': request.source.name,
          if (request.participants.isNotEmpty) 'participants': request.participants,
          if (request.dovetailProjectId != null) 'dovetail_project_id': request.dovetailProjectId,
        });
        return callFromJson(_json(res));
      });

  @override
  Future<Call> uploadFile(String callId, MediaFile file, {void Function(int sent, int total)? onProgress}) =>
      _guard(() async {
        final res = await _dio.put<dynamic>(
          '/calls/$callId/file',
          data: file.openRead(),
          options: Options(
            headers: {
              Headers.contentLengthHeader: file.size,
              Headers.contentTypeHeader: file.mimeType,
            },
            // Gros fichiers : pas de délai d'envoi.
            sendTimeout: Duration.zero,
          ),
          onSendProgress: onProgress,
        );
        return callFromJson(_json(res));
      });

  @override
  Future<Call> retry(String id) =>
      _guard(() async => callFromJson(_json(await _dio.post<dynamic>('/calls/$id/retry'))));

  @override
  Future<Call> rename(String id, String title) =>
      _guard(() async => callFromJson(_json(await _dio.patch<dynamic>('/calls/$id', data: {'title': title}))));

  @override
  Future<List<String>> suggestTitles(String id) => _guard(() async {
        final res = await _dio.post<dynamic>('/calls/$id/title-suggestions');
        return ((_json(res)['titles'] as List?) ?? const []).cast<String>();
      });

  @override
  Future<Call> importFromDovetail(String url, {List<String> participants = const []}) => _guard(() async {
        final res = await _dio.post<dynamic>('/calls/import/dovetail', data: {
          'url': url,
          if (participants.isNotEmpty) 'participants': participants,
        });
        return callFromJson(_json(res));
      });

  @override
  Future<Call> updateParticipants(String id, List<String> participants) => _guard(
        () async => callFromJson(_json(await _dio.patch<dynamic>('/calls/$id', data: {'participants': participants}))),
      );

  @override
  Future<Call> updateFolders(String id, List<String> folderIds) => _guard(
        () async => callFromJson(_json(await _dio.patch<dynamic>('/calls/$id', data: {'folder_ids': folderIds}))),
      );

  @override
  Future<CallTranscript> getTranscript(String id) =>
      _guard(() async => transcriptFromJson(_json(await _dio.get<dynamic>('/calls/$id/transcript'))));

  @override
  Future<CallTranscript> updateTranscript(String id, TranscriptEdit edit) => _guard(() async {
        final res = await _dio.patch<dynamic>('/calls/$id/transcript', data: transcriptEditToJson(edit));
        return transcriptFromJson(_json(res));
      });

  @override
  Future<String> transcriptVtt(String id) => _guard(() async {
        final res = await _dio.get<String>(
          '/calls/$id/transcript.vtt',
          options: Options(responseType: ResponseType.plain),
        );
        return res.data ?? '';
      });

  @override
  Future<Call> refreshTranscript(String id, {bool overwrite = false}) => _guard(() async {
        final res = await _dio.post<dynamic>('/calls/$id/transcript/refresh', data: {'overwrite': overwrite});
        return callFromJson(_json(res));
      });

  @override
  Future<DiarizationReport> previewReview(String id, ReviewDecision decision) => _guard(() async {
        final res = await _dio.post<dynamic>('/calls/$id/review/preview', data: reviewToJson(decision));
        return diarizationFromJson(_json(res));
      });

  @override
  Future<Call> submitReview(String id, ReviewDecision decision) => _guard(() async {
        final res = await _dio.post<dynamic>('/calls/$id/review', data: reviewToJson(decision));
        return callFromJson(_json(res));
      });

  @override
  Future<void> delete(String id) => _guard(() async {
        await _dio.delete<dynamic>('/calls/$id');
      });

  @override
  Future<List<DovetailProject>> dovetailProjects() => _guard(() async {
        final res = await _dio.get<dynamic>('/dovetail/projects');
        return ((_json(res)['projects'] as List?) ?? const []).map((e) {
          final p = (e as Map).cast<String, dynamic>();
          return DovetailProject(id: p['id'] as String, title: p['title'] as String? ?? p['id'] as String);
        }).toList();
      });

  @override
  Future<ServerModels> serverModels() =>
      _guard(() async => serverModelsFromJson(_json(await _dio.get<dynamic>('/settings/models'))));

  @override
  Future<ServerModels> updateServerModels(Map<ModelKind, String?> changes) => _guard(() async {
        final res = await _dio.patch<dynamic>(
          '/settings/models',
          data: {for (final change in changes.entries) change.key.name: change.value},
        );
        return serverModelsFromJson(_json(res));
      });

  @override
  Future<ServerInfo> serverInfo() =>
      _guard(() async => serverInfoFromJson(_json(await _dio.get<dynamic>('/config'))));
}
