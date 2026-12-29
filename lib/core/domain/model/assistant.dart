enum ChatRole { user, assistant }

/// Message d'une conversation avec l'assistant.
class ChatMessage {
  final ChatRole role;
  final String text;

  const ChatMessage(this.role, this.text);
}

/// Fin de réponse : complète, coupée (trop longue) ou déclinée par le modèle.
enum AssistantOutcome { complete, truncated, refused }

/// Événement d'une réponse en cours.
sealed class AssistantEvent {
  const AssistantEvent();
}

/// Étape en cours (« Recherche « budget » »).
class AssistantStatus extends AssistantEvent {
  final String text;
  const AssistantStatus(this.text);
}

/// Morceau de texte à ajouter à la réponse.
class AssistantDelta extends AssistantEvent {
  final String text;
  const AssistantDelta(this.text);
}

class AssistantDone extends AssistantEvent {
  final AssistantOutcome outcome;
  const AssistantDone(this.outcome);
}
