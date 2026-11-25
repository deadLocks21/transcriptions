import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/model/upload.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/uploads_providers.dart';

part 'calls_providers.g.dart';

/// Rafraîchit le provider après [delay] (suivi du traitement serveur).
void _refreshIn(Ref ref, Duration delay) {
  final timer = Timer(delay, ref.invalidateSelf);
  ref.onDispose(timer.cancel);
}

@riverpod
Future<List<Call>> calls(Ref ref) async {
  final list = await ref.watch(callsRepositoryProvider).list();
  final uploading = ref.watch(uploadsControllerProvider).any((t) => t.phase == UploadPhase.uploading);
  _refreshIn(ref, list.any((c) => c.isActive) || uploading ? const Duration(seconds: 2) : const Duration(seconds: 20));
  return list;
}

@riverpod
Future<Call> callDetail(Ref ref, String id) async {
  final call = await ref.watch(callsRepositoryProvider).get(id);
  if (call.isActive) _refreshIn(ref, const Duration(seconds: 2));
  return call;
}

@riverpod
Future<ServerInfo> serverInfo(Ref ref) => ref.watch(callsRepositoryProvider).serverInfo();

@riverpod
Future<List<DovetailProject>> dovetailProjects(Ref ref) async {
  final projects = await ref.watch(callsRepositoryProvider).dovetailProjects();
  ref.keepAlive();
  return projects;
}
