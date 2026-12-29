import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transcriptions/core/domain/model/assistant.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/infrastructure/api/dio_assistant_repository.dart';

const _question = [ChatMessage(ChatRole.user, 'Budget ?')];

void main() {
  late HttpServer server;
  late DioAssistantRepository repository;
  late Future<void> Function(HttpRequest request) handler;
  var expired = 0;

  setUp(() async {
    expired = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) => handler(r));
    repository = DioAssistantRepository(
      Dio(BaseOptions(baseUrl: 'http://127.0.0.1:${server.port}')),
      onUnauthorized: () => expired++,
    );
  });
  tearDown(() => server.close(force: true));

  void sse(HttpResponse res, String event, Map<String, dynamic> data) =>
      res.write('event: $event\ndata: ${jsonEncode(data)}\n\n');

  HttpResponse open(HttpRequest r) => r.response
    ..bufferOutput = false
    ..headers.set('content-type', 'text/event-stream; charset=utf-8');

  test('le texte arrive au fil de l’eau, avant la fin de la réponse', () async {
    final shown = Completer<void>();
    late Object? body;
    handler = (r) async {
      body = jsonDecode(await utf8.decodeStream(r));
      final res = open(r);
      sse(res, 'delta', {'text': 'Validé'});
      // La suite n'est envoyée qu'une fois le premier morceau reçu par l'app.
      await shown.future.timeout(const Duration(seconds: 5));
      sse(res, 'done', {'outcome': 'complete'});
      await res.close();
    };
    final events = <AssistantEvent>[];
    await for (final e in repository.ask(_question)) {
      events.add(e);
      if (!shown.isCompleted) shown.complete();
    }
    expect(body, {
      'messages': [
        {'role': 'user', 'text': 'Budget ?'},
      ],
    });
    expect((events.first as AssistantDelta).text, 'Validé');
    expect(events.last, isA<AssistantDone>());
  });

  test('arrêter ferme la connexion', () async {
    final closed = Completer<void>();
    handler = (r) async {
      await r.drain<void>();
      // Connexion brute : la réponse reste ouverte et sa fermeture par l'app est visible.
      final socket = await r.response.detachSocket(writeHeaders: false);
      socket.write('HTTP/1.1 200 OK\r\ncontent-type: text/event-stream\r\n\r\n');
      socket.write('event: delta\ndata: {"text":"..."}\n\n');
      socket.listen((_) {}, onDone: closed.complete, onError: (_) => closed.complete());
    };
    final first = Completer<void>();
    final sub = repository.ask(_question).listen((_) => first.complete());
    await first.future.timeout(const Duration(seconds: 5));
    await sub.cancel();
    await closed.future.timeout(const Duration(seconds: 5));
  });

  for (final (status, code, sessions) in [
    (429, 'rate_limited', 0),
    (503, 'assistant_disabled', 0),
    (401, 'invalid_token', 1),
  ]) {
    test('refus $status : code du serveur, session expirée seulement sur 401', () async {
      handler = (r) async {
        await r.drain<void>();
        r.response
          ..statusCode = status
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              'error': {'code': code, 'message': 'x'},
            }),
          );
        await r.response.close();
      };
      await expectLater(
        repository.ask(_question),
        emitsInOrder([
          emitsError(isA<ApiException>().having((e) => (e.code, e.status), 'code', (code, status))),
          emitsDone,
        ]),
      );
      expect(expired, sessions);
    });
  }
}
