import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/model/transcript.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';

part 'calls_providers.g.dart';

/// Nouvel essai tant que le serveur est injoignable ou en erreur (réseau, 5xx,
/// 408, 429), sans limite de nombre et au plus toutes les 5 s : la liste et le
/// détail repartent seuls quand l'API revient. La politique par défaut de
/// Riverpod abandonne après 10 essais (~40 s) et l'écran restait figé sur
/// l'erreur. Pas de nouvel essai sur une erreur client (jeton refusé, appel
/// supprimé) ni sur un bug (`Error`) : « Réessayer » reste là pour ça.
Duration? retryUntilServerBack(int retryCount, Object error) {
  if (error is Error || error is ProviderException) return null;
  if (error is ApiException) {
    final status = error.status;
    final clientError = status != null && status >= 400 && status < 500 && status != 408 && status != 429;
    if (clientError) return null;
  }
  const first = Duration(milliseconds: 200);
  const max = Duration(seconds: 5);
  return retryCount >= 5 ? max : first * (1 << retryCount);
}

/// Rafraîchit le provider après [delay] (suivi du traitement serveur).
///
/// Appelé après un `await` : si le provider a été invalidé entre-temps (fin
/// d'envoi, rafraîchissement manuel), ce `ref` est périmé et son `onDispose` a
/// déjà été joué — le minuteur ne serait jamais annulé. On vérifie donc
/// `ref.mounted` à la pose et au déclenchement.
void _refreshIn(Ref ref, Duration delay) {
  if (!ref.mounted) return;
  final timer = Timer(delay, () {
    if (ref.mounted) ref.invalidateSelf();
  });
  ref.onDispose(timer.cancel);
}

/// Liste des appels, du plus récent au plus ancien (date d'enregistrement), rafraîchie toutes les 2 s tant qu'un appel est en cours
/// (un envoi en cours compte : l'appel est déjà déclaré, `awaitingUpload`).
///
/// Ne surveille PAS la file d'uploads : c'est elle qui invalide cette liste à
/// la création et à la fin d'un envoi, et Riverpod refuse qu'un provider
/// invalide un provider qui dépend de lui (`CircularDependencyError`).
@Riverpod(retry: retryUntilServerBack)
Future<List<Call>> calls(Ref ref) async {
  final list = await ref.watch(callsRepositoryProvider).list();
  _refreshIn(ref, list.any((c) => c.isActive) ? const Duration(seconds: 2) : const Duration(seconds: 20));
  return [...list]..sort(compareByDateDesc);
}

/// Détail d'un appel : suivi rapproché pendant le traitement et l'écriture de
/// transcription.md sur kDrive, plus espacé tant que Dovetail transcrit.
@Riverpod(retry: retryUntilServerBack)
Future<Call> callDetail(Ref ref, String id) async {
  final call = await ref.watch(callsRepositoryProvider).get(id);
  if (call.isActive || call.transcript.kdrive == KdriveSync.pending) {
    _refreshIn(ref, const Duration(seconds: 2));
  } else if (call.transcript.status == TranscriptStatus.waiting) {
    _refreshIn(ref, const Duration(seconds: 30));
  }
  return call;
}

@riverpod
Future<ServerInfo> serverInfo(Ref ref) => ref.watch(callsRepositoryProvider).serverInfo();

@riverpod
Future<ServerModels> serverModels(Ref ref) => ref.watch(callsRepositoryProvider).serverModels();

@riverpod
Future<List<DovetailProject>> dovetailProjects(Ref ref) async {
  final projects = await ref.watch(callsRepositoryProvider).dovetailProjects();
  ref.keepAlive();
  return projects;
}
