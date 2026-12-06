import 'package:dio/dio.dart';
import 'package:transcriptions/core/domain/model/folder.dart';
import 'package:transcriptions/core/domain/services/folders.repository.dart';
import 'package:transcriptions/infrastructure/api/json_mappers.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';

class DioFoldersRepository implements FoldersRepository {
  final Dio _dio;

  DioFoldersRepository(this._dio);

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } catch (e) {
      throw toApiException(e);
    }
  }

  Folder _folder(Response<dynamic> res) => folderFromJson((res.data as Map).cast<String, dynamic>());

  @override
  Future<List<Folder>> list() => _guard(() async {
    final res = await _dio.get<dynamic>('/folders');
    final raw = ((res.data as Map)['folders'] as List?) ?? const [];
    return raw.map((e) => folderFromJson((e as Map).cast<String, dynamic>())).toList();
  });

  @override
  Future<Folder> create(String name, {String? parentId}) =>
      _guard(() async => _folder(await _dio.post<dynamic>('/folders', data: {'name': name, 'parent_id': parentId})));

  @override
  Future<Folder> rename(String id, String name) =>
      _guard(() async => _folder(await _dio.patch<dynamic>('/folders/$id', data: {'name': name})));

  @override
  Future<Folder> move(String id, String? parentId) =>
      _guard(() async => _folder(await _dio.patch<dynamic>('/folders/$id', data: {'parent_id': parentId})));

  @override
  Future<Folder> setArchived(String id, bool archived) =>
      _guard(() async => _folder(await _dio.patch<dynamic>('/folders/$id', data: {'archived': archived})));

  @override
  Future<void> delete(String id) => _guard(() async {
    await _dio.delete<dynamic>('/folders/$id');
  });

  List<FolderShare> _shares(Response<dynamic> res) => (((res.data as Map)['shares'] as List?) ?? const [])
      .map((e) => folderShareFromJson((e as Map).cast<String, dynamic>()))
      .toList();

  @override
  Future<List<FolderShare>> shares(String id) =>
      _guard(() async => _shares(await _dio.get<dynamic>('/folders/$id/shares')));

  @override
  Future<List<FolderShare>> share(String id, String phoneNumber) =>
      _guard(() async => _shares(await _dio.post<dynamic>('/folders/$id/shares', data: {'phone_number': phoneNumber})));

  @override
  Future<void> unshare(String id, String userId) => _guard(() async {
    await _dio.delete<dynamic>('/folders/$id/shares/$userId');
  });
}
