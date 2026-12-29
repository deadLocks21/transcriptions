import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transcriptions/core/domain/model/assistant.dart';
import 'package:transcriptions/core/domain/services/calls.repository.dart';
import 'package:transcriptions/infrastructure/providers/assistant_providers.dart';
import 'package:transcriptions/ui/pages/assistant/answer_text.widget.dart';
import 'package:transcriptions/ui/router/app_router.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';

/// Conversation avec l'assistant : retrouver des appels, poser des questions
/// sur ce qui s'y est dit. Une citation ouvre l'appel à la réplique citée.
class AssistantPage extends ConsumerStatefulWidget {
  const AssistantPage({super.key});

  @override
  ConsumerState<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends ConsumerState<AssistantPage> {
  final _input = TextEditingController();
  final _focus = FocusNode();

  static const _examples = [
    'Quels sont mes derniers appels, et de quoi parlent-ils ?',
    'Dans quels appels a-t-on parlé de budget ?',
    'Qu’est-ce que je me suis engagé à faire cette semaine ?',
  ];

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _send() {
    if (_input.text.trim().isEmpty || ref.read(assistantChatProvider).busy) return;
    ref.read(assistantChatProvider.notifier).ask(_input.text);
    _input.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(assistantChatProvider);
    final controller = ref.read(assistantChatProvider.notifier);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Assistant'),
        actions: [
          IconButton(
            tooltip: 'Nouvelle conversation',
            onPressed: chat.messages.isEmpty ? null : controller.clear,
            icon: const Icon(Icons.add_comment_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              children: [
                Expanded(child: chat.messages.isEmpty ? _empty(controller) : _conversation(chat, controller)),
                _composer(chat, controller),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty(AssistantChat controller) {
    final muted = context.appColors.muted;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.forum_outlined, size: 40, color: muted),
            const SizedBox(height: 12),
            Text('Interrogez vos appels', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Retrouvez une conversation par personne, sujet ou date, ou posez une question sur ce qui s’y est dit.',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted),
            ),
            const SizedBox(height: 20),
            for (final example in _examples)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  onPressed: () => controller.ask(example),
                  child: Text(example, textAlign: TextAlign.center),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _conversation(AssistantChatState chat, AssistantChat controller) {
    final items = [
      for (final m in chat.messages) m.role == ChatRole.user ? _question(m.text) : _answer(m.text),
      if (chat.busy) _Progress(chat.status ?? (chat.messages.last.role == ChatRole.user ? 'Réflexion…' : 'Rédaction…')),
      if (_notice(chat) case final notice?) _Notice(notice, onRetry: controller.retry),
    ];
    // Liste inversée : reste calée sur la fin pendant que la réponse s'écrit.
    return SelectionArea(
      child: ListView.separated(
        reverse: true,
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 16),
        itemBuilder: (_, i) => items[items.length - 1 - i],
      ),
    );
  }

  Widget _question(String text) => Align(
    alignment: Alignment.centerRight,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 640),
      margin: const EdgeInsets.only(left: 40),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.onSecondaryContainer)),
    ),
  );

  Widget _answer(String text) => Align(
    alignment: Alignment.centerLeft,
    child: AnswerText(text, onCitation: (c) => context.push(AppRoutes.call(c.callId, at: c.at))),
  );

  String? _notice(AssistantChatState chat) => switch ((chat.error, chat.outcome)) {
    (final error?, _) => _errorMessage(error),
    (_, AssistantOutcome.truncated) => 'Réponse incomplète : la question demande trop de lecture. Précisez-la.',
    (_, AssistantOutcome.refused) => 'Claude n’a pas pu répondre à cette demande.',
    _ => null,
  };

  Widget _composer(AssistantChatState chat, AssistantChat controller) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
    child: Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              // Entrée envoie, Maj + Entrée va à la ligne (clavier physique).
              child: CallbackShortcuts(
                bindings: {const SingleActivator(LogicalKeyboardKey.enter): _send},
                child: TextField(
                  controller: _input,
                  focusNode: _focus,
                  autofocus: !isCompactWidth(context),
                  minLines: 1,
                  maxLines: 6,
                  maxLength: 8000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Posez une question sur vos appels', counterText: ''),
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (chat.busy)
              IconButton.filledTonal(tooltip: 'Arrêter', onPressed: controller.stop, icon: const Icon(Icons.stop))
            else
              IconButton.filled(tooltip: 'Envoyer', onPressed: _send, icon: const Icon(Icons.arrow_upward)),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Réponses rédigées par Claude d’après les transcriptions : vérifiez les passages cités.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.appColors.muted),
        ),
      ],
    ),
  );
}

String _errorMessage(ApiException e) => switch (e.code) {
  'rate_limited' => 'Nombre de questions par jour atteint. Réessayez demain.',
  'assistant_no_credit' => 'Les crédits Claude du serveur sont épuisés.',
  'assistant_busy' => 'Claude est très sollicité. Réessayez dans un instant.',
  'assistant_unavailable' || 'assistant_disabled' => 'L’assistant est indisponible.',
  'network_error' => e.message ?? 'Serveur injoignable.',
  _ => 'La réponse a échoué ($e).',
};

class _Progress extends StatelessWidget {
  final String label;

  const _Progress(this.label);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2)),
      const SizedBox(width: 10),
      Expanded(
        child: Text(label, style: TextStyle(color: context.appColors.muted)),
      ),
    ],
  );
}

class _Notice extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _Notice(this.message, {required this.onRetry});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(Icons.error_outline, size: 18, color: context.appColors.warning),
      const SizedBox(width: 8),
      Expanded(child: Text(message)),
      TextButton(onPressed: onRetry, child: const Text('Réessayer')),
    ],
  );
}
