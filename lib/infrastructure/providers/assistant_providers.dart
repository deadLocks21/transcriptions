import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/domain/model/assistant.dart';
import 'package:transcriptions/core/domain/services/assistant.repository.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/infrastructure/api/dio_assistant_repository.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_assistant_repository.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';

part 'assistant_providers.g.dart';

@Riverpod(keepAlive: true)
AssistantRepository assistantRepository(Ref ref) {
  if (ref.watch(apiSettingsControllerProvider).value?.isMemory ?? false) return InMemoryAssistantRepository();
  return DioAssistantRepository(
    ref.watch(dioProvider),
    onUnauthorized: () => ref.read(sessionControllerProvider.notifier).expire(),
  );
}

class AssistantChatState {
  /// Échanges affichés ; pendant une réponse, le dernier message est la réponse partielle.
  final List<ChatMessage> messages;

  /// Réponse en cours.
  final bool busy;

  /// Étape en cours (recherche, lecture), effacée dès que le texte arrive.
  final String? status;

  /// Fin anormale de la dernière réponse, à afficher.
  final ApiException? error;
  final AssistantOutcome outcome;

  const AssistantChatState({
    this.messages = const [],
    this.busy = false,
    this.status,
    this.error,
    this.outcome = AssistantOutcome.complete,
  });
}

/// Conversation avec l'assistant, gardée tant que l'app est ouverte (rien n'est
/// enregistré, ni sur l'appareil ni sur le serveur) et vidée au changement de compte.
@Riverpod(keepAlive: true)
class AssistantChat extends _$AssistantChat {
  /// Messages renvoyés au serveur à chaque question (il en accepte 60).
  static const _maxHistory = 40;

  StreamSubscription<AssistantEvent>? _answer;

  @override
  AssistantChatState build() {
    ref.watch(currentSessionProvider.select((s) => s?.user.id));
    ref.onDispose(() => _answer?.cancel());
    return const AssistantChatState();
  }

  void ask(String question) {
    final text = question.trim();
    if (text.isEmpty || state.busy) return;
    _send([...state.messages, ChatMessage(ChatRole.user, text)]);
  }

  /// Repose la dernière question (après une erreur), sans la réponse partielle.
  void retry() {
    final last = state.messages.lastIndexWhere((m) => m.role == ChatRole.user);
    if (last >= 0 && !state.busy) _send(state.messages.sublist(0, last + 1));
  }

  /// Arrête la réponse ; le texte déjà reçu reste.
  void stop() {
    _answer?.cancel();
    if (state.busy) state = AssistantChatState(messages: state.messages);
  }

  void clear() {
    _answer?.cancel();
    state = const AssistantChatState();
  }

  void _send(List<ChatMessage> conversation) {
    state = AssistantChatState(messages: conversation, busy: true);
    final history = conversation
        .skip(conversation.length > _maxHistory ? conversation.length - _maxHistory : 0)
        .skipWhile((m) => m.role != ChatRole.user)
        .toList();
    var answer = '';
    List<ChatMessage> withAnswer() =>
        answer.isEmpty ? conversation : [...conversation, ChatMessage(ChatRole.assistant, answer)];

    _answer?.cancel();
    _answer = ref
        .read(assistantRepositoryProvider)
        .ask(history)
        .listen(
          (event) {
            switch (event) {
              case AssistantStatus(:final text):
                state = AssistantChatState(messages: withAnswer(), busy: true, status: text);
              case AssistantDelta(:final text):
                answer += text;
                state = AssistantChatState(messages: withAnswer(), busy: true);
              case AssistantDone(:final outcome):
                state = AssistantChatState(messages: withAnswer(), outcome: outcome);
            }
          },
          onError: (Object e) => state = AssistantChatState(messages: withAnswer(), error: toApiException(e)),
          cancelOnError: true,
        );
  }
}
