import 'package:transcriptions/core/domain/model/assistant.dart';

/// Port de l'assistant : questions sur les transcriptions visibles par le compte.
abstract interface class AssistantRepository {
  /// Répond au dernier message de [conversation]. Le flux finit après
  /// [AssistantDone] ou en erreur ; annuler l'abonnement arrête la réponse.
  Stream<AssistantEvent> ask(List<ChatMessage> conversation);
}
