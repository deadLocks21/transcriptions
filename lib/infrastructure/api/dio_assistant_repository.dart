import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:transcriptions/core/domain/model/assistant.dart';
import 'package:transcriptions/core/domain/services/assistant.repository.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';

/// `POST /assistant/messages`, réponse en flux (SSE). Sur web, le navigateur ne
/// livre la réponse à Dio qu'une fois complète : elle s'affiche d'un coup.
class DioAssistantRepository implements AssistantRepository {
  final Dio _dio;
  final void Function()? _onUnauthorized;

  DioAssistantRepository(this._dio, {void Function()? onUnauthorized}) : _onUnauthorized = onUnauthorized;

  @override
  Stream<AssistantEvent> ask(List<ChatMessage> conversation) {
    final cancel = CancelToken();
    StreamSubscription<AssistantEvent>? events;
    late final StreamController<AssistantEvent> out;
    out = StreamController<AssistantEvent>(
      onListen: () async {
        try {
          final body = await _send(conversation, cancel);
          if (cancel.isCancelled) return;
          events = parseAssistantEvents(
            body.stream,
          ).listen(out.add, onError: (Object e) => out.addError(toApiException(e)), onDone: out.close);
        } catch (e) {
          if (cancel.isCancelled) return;
          out.addError(toApiException(e));
          await out.close();
        }
      },
      // Couper la connexion arrête aussi le modèle côté serveur.
      onCancel: () async {
        cancel.cancel();
        try {
          await events?.cancel();
        } on DioException {
          // L'annulation elle-même, remontée par le flux abandonné.
        }
      },
    );
    return out.stream;
  }

  Future<ResponseBody> _send(List<ChatMessage> conversation, CancelToken cancel) async {
    final res = await _dio.post<ResponseBody>(
      '/assistant/messages',
      data: {
        'messages': [
          for (final m in conversation) {'role': m.role.name, 'text': m.text},
        ],
      },
      cancelToken: cancel,
      options: Options(
        responseType: ResponseType.stream,
        receiveTimeout: const Duration(minutes: 10),
        // Le corps d'une erreur arrive lui aussi en flux : lu ci-dessous.
        validateStatus: (_) => true,
      ),
    );
    final body = res.data!;
    if (res.statusCode == 200) return body;

    final raw = await utf8.decodeStream(body.stream.cast<List<int>>());
    Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException {
      json = null; // page d'erreur d'un proxy
    }
    final error = json is Map && json['error'] is Map ? json['error'] as Map : const {};
    final code = error['code'] as String? ?? 'http_${res.statusCode}';
    if (res.statusCode == 401 && code == 'invalid_token') _onUnauthorized?.call();
    throw ApiException(code, message: error['message'] as String?, status: res.statusCode);
  }
}

/// Lit les événements SSE `status`, `delta`, `done` et `error` (levé en [ApiException]).
/// Un flux coupé avant la fin est une erreur : la réponse affichée serait incomplète.
Stream<AssistantEvent> parseAssistantEvents(Stream<List<int>> bytes) async* {
  var event = '';
  var data = '';
  await for (final line in bytes.cast<List<int>>().transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.startsWith('event:')) {
      event = line.substring(6).trim();
    } else if (line.startsWith('data:')) {
      data = line.substring(5).trim();
    } else if (line.isEmpty && event.isNotEmpty) {
      final json = (jsonDecode(data) as Map).cast<String, dynamic>();
      switch (event) {
        case 'status':
          yield AssistantStatus(json['text'] as String);
        case 'delta':
          yield AssistantDelta(json['text'] as String);
        case 'done':
          yield AssistantDone(AssistantOutcome.values.asNameMap()[json['outcome']] ?? AssistantOutcome.complete);
          return;
        case 'error':
          throw ApiException(json['code'] as String? ?? 'error');
      }
      event = '';
      data = '';
    }
  }
  throw const ApiException('network_error', message: 'Réponse interrompue');
}
