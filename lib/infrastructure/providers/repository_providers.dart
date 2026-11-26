import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/core/domain/services/file_saver.dart';
import 'package:transcriptions/core/domain/services/folders.repository.dart';
import 'package:transcriptions/infrastructure/api/dio_calls_repository.dart';
import 'package:transcriptions/infrastructure/api/dio_folders_repository.dart';
import 'package:transcriptions/infrastructure/files/file_picker_saver.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_folders_repository.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';

part 'repository_providers.g.dart';

ApiSettings _settings(Ref ref) => ref.watch(apiSettingsControllerProvider).value ?? ApiSettings.empty;

@Riverpod(keepAlive: true)
Dio dio(Ref ref) {
  final settings = _settings(ref);
  final dio = Dio(BaseOptions(
    baseUrl: settings.baseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(minutes: 2),
  ));
  dio.interceptors.add(AuthInterceptor(() => settings.token));
  ref.onDispose(dio.close);
  return dio;
}

/// `memory` → données de démo en mémoire, sinon l'API.
@Riverpod(keepAlive: true)
CallsRepository callsRepository(Ref ref) {
  final settings = _settings(ref);
  if (settings.isMemory) return InMemoryCallsRepository();
  return DioCallsRepository(ref.watch(dioProvider));
}

@Riverpod(keepAlive: true)
FoldersRepository foldersRepository(Ref ref) {
  final settings = _settings(ref);
  if (settings.isMemory) return InMemoryFoldersRepository();
  return DioFoldersRepository(ref.watch(dioProvider));
}

@Riverpod(keepAlive: true)
FileSaver fileSaver(Ref ref) => FilePickerSaver();
