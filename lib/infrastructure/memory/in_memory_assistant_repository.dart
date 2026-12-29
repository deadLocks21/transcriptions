import 'package:transcriptions/core/domain/model/assistant.dart';
import 'package:transcriptions/core/domain/services/assistant.repository.dart';

/// Mode démo : réponse fixe qui cite un appel de démonstration.
class InMemoryAssistantRepository implements AssistantRepository {
  @override
  Stream<AssistantEvent> ask(List<ChatMessage> conversation) async* {
    yield AssistantStatus('Recherche « ${conversation.last.text} »');
    await Future<void>.delayed(const Duration(milliseconds: 400));
    const answer =
        '**Réponse simulée** (mode démo).\n\n'
        '- Un passage à relire : [Appel client Dupont, 00:05](call:demo-audio?t=00:05)';
    for (final word in answer.split(RegExp('(?<= )'))) {
      yield AssistantDelta(word);
    }
    yield const AssistantDone(AssistantOutcome.complete);
  }
}
