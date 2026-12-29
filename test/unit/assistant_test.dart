import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transcriptions/core/domain/model/assistant.dart';
import 'package:transcriptions/core/domain/services/assistant.repository.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/infrastructure/api/dio_assistant_repository.dart';
import 'package:transcriptions/infrastructure/providers/assistant_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';

/// Réponses pilotées par le test, une par question.
class _Scripted implements AssistantRepository {
  final asked = <List<ChatMessage>>[];
  final answers = <StreamController<AssistantEvent>>[];
  int cancelled = 0;

  @override
  Stream<AssistantEvent> ask(List<ChatMessage> conversation) {
    asked.add(conversation);
    final c = StreamController<AssistantEvent>(onCancel: () => cancelled++);
    answers.add(c);
    return c.stream;
  }
}

Stream<List<int>> _bytes(String sse, {int size = 7}) async* {
  final all = utf8.encode(sse);
  for (var i = 0; i < all.length; i += size) {
    yield all.sublist(i, i + size > all.length ? all.length : i + size);
  }
}

void main() {
  group('flux SSE', () {
    test('événements découpés n’importe où, accents et pings compris', () async {
      final events = await parseAssistantEvents(
        _bytes(
          'event: status\ndata: {"text":"Recherche « été »"}\n\n: ping\n\n'
          'event: delta\ndata: {"text":"Réponse\\n"}\n\nevent: done\ndata: {"outcome":"truncated"}\n\n',
        ),
      ).toList();
      expect((events[0] as AssistantStatus).text, 'Recherche « été »');
      expect((events[1] as AssistantDelta).text, 'Réponse\n');
      expect((events[2] as AssistantDone).outcome, AssistantOutcome.truncated);
      expect(events, hasLength(3));
    });

    test('erreur du serveur et coupure', () async {
      Matcher code(String c) => throwsA(isA<ApiException>().having((e) => e.code, 'code', c));
      await expectLater(
        parseAssistantEvents(_bytes('event: error\ndata: {"code":"assistant_no_credit"}\n\n')).toList(),
        code('assistant_no_credit'),
      );
      await expectLater(
        parseAssistantEvents(_bytes('event: delta\ndata: {"text":"début"}\n\n')).toList(),
        code('network_error'),
      );
    });
  });

  group('conversation', () {
    late _Scripted server;
    late ProviderContainer container;
    AssistantChat chat() => container.read(assistantChatProvider.notifier);
    AssistantChatState state() => container.read(assistantChatProvider);
    List<String> texts() => [for (final m in state().messages) m.text];

    setUp(() {
      server = _Scripted();
      container = ProviderContainer(
        overrides: [
          assistantRepositoryProvider.overrideWithValue(server),
          currentSessionProvider.overrideWithValue(null),
        ],
      );
      addTearDown(container.dispose);
    });

    test('réponse au fil de l’eau, puis question suivante avec l’historique', () async {
      chat().ask('  Budget ?  ');
      chat().ask('ignorée : réponse en cours');
      server.answers.single.add(const AssistantStatus('Recherche'));
      await pumpEventQueue();
      expect((state().busy, state().status), (true, 'Recherche'));
      expect(texts(), ['Budget ?']);

      server.answers.single
        ..add(const AssistantDelta('Validé '))
        ..add(const AssistantDelta('en mars.'))
        ..add(const AssistantDone(AssistantOutcome.complete));
      await pumpEventQueue();
      expect((state().busy, state().status), (false, null));
      expect(texts(), ['Budget ?', 'Validé en mars.']);

      chat().ask('Par qui ?');
      expect([for (final m in server.asked.last) m.text], ['Budget ?', 'Validé en mars.', 'Par qui ?']);
    });

    test('erreur puis nouvel essai : la réponse partielle n’est pas renvoyée', () async {
      chat().ask('Budget ?');
      server.answers.single
        ..add(const AssistantDelta('Val'))
        ..addError(const ApiException('assistant_busy'));
      await pumpEventQueue();
      expect((state().busy, state().error?.code), (false, 'assistant_busy'));
      expect(texts(), ['Budget ?', 'Val']);

      chat().retry();
      expect((state().busy, state().error), (true, null));
      expect([for (final m in server.asked.last) m.text], ['Budget ?']);
    });

    test('arrêter coupe la réponse et garde le texte reçu ; effacer vide tout', () async {
      chat().ask('Budget ?');
      server.answers.single.add(const AssistantDelta('Début'));
      await pumpEventQueue();
      chat().stop();
      expect((state().busy, server.cancelled), (false, 1));
      expect(texts(), ['Budget ?', 'Début']);
      chat().clear();
      expect(texts(), isEmpty);
    });

    test('longue conversation : seuls les derniers messages partent, en commençant par une question', () async {
      for (var i = 0; i < 25; i++) {
        chat().ask('q$i');
        server.answers.last
          ..add(AssistantDelta('r$i'))
          ..add(const AssistantDone(AssistantOutcome.complete));
        await pumpEventQueue();
      }
      expect(server.asked.last.length, lessThanOrEqualTo(40));
      expect(server.asked.last.first.role, ChatRole.user);
      expect(server.asked.last.last.text, 'q24');
    });
  });
}
