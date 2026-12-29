import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:transcriptions/ui/utils/format.dart';

/// Appel cité par l'assistant, et l'instant de la réplique s'il est donné.
typedef CallCitation = ({String callId, Duration? at});

final _citation = RegExp(r'\[((?:[^\[\]]|\[[^\[\]]*\])+)\]\(call:([^)\s?]+)(?:\?t=([\d:]+))?\)');

/// Lien pas encore reçu en entier (fin d'une réponse en cours) : seul son titre est montré.
final _partialLink = RegExp(r'\[((?:[^\[\]]|\[[^\[\]]*\])*)(?:\](?:\([^)]*)?)?$');

/// Réponse de l'assistant : paragraphes, puces, gras et citations d'appels
/// cliquables. Le reste du Markdown n'est pas demandé au modèle.
class AnswerText extends StatefulWidget {
  final String text;
  final ValueChanged<CallCitation> onCitation;

  const AnswerText(this.text, {super.key, required this.onCitation});

  @override
  State<AnswerText> createState() => _AnswerTextState();
}

class _AnswerTextState extends State<AnswerText> {
  final _recognizers = <TapGestureRecognizer>[];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  /// `**gras**` ; un `**` pas encore refermé est masqué.
  List<InlineSpan> _bold(String text) => [
    for (final (i, part) in text.split('**').indexed)
      if (part.isNotEmpty)
        TextSpan(
          text: part,
          style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null,
        ),
  ];

  List<InlineSpan> _inline(String text) {
    final spans = <InlineSpan>[];
    var from = 0;
    for (final m in _citation.allMatches(text)) {
      spans.addAll(_bold(text.substring(from, m.start)));
      final citation = (callId: m[2]!, at: m[3] == null ? null : parseClock(m[3]!));
      final tap = TapGestureRecognizer()..onTap = () => widget.onCitation(citation);
      _recognizers.add(tap);
      spans.add(
        TextSpan(
          text: m[1]!.replaceAll('**', ''),
          style: TextStyle(color: Theme.of(context).colorScheme.primary, decoration: TextDecoration.underline),
          recognizer: tap,
          mouseCursor: SystemMouseCursors.click,
        ),
      );
      from = m.end;
    }
    final rest = text.substring(from).replaceFirstMapped(_partialLink, (m) => m[1]!);
    return spans..addAll(_bold(rest));
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final style = Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.45);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final raw in widget.text.split('\n'))
          if (raw.trim().isEmpty)
            const SizedBox(height: 8)
          else if (RegExp(r'^\s*[-*•]\s+').firstMatch(raw) case final bullet?)
            Padding(
              padding: EdgeInsets.only(left: raw.startsWith(RegExp(r'\s')) ? 20 : 4, top: 2, bottom: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: style),
                  Expanded(
                    child: Text.rich(TextSpan(children: _inline(raw.substring(bullet.end))), style: style),
                  ),
                ],
              ),
            )
          else if (RegExp(r'^#{1,6}\s+').firstMatch(raw) case final heading?)
            Text.rich(
              TextSpan(children: _inline(raw.substring(heading.end))),
              style: style?.copyWith(fontWeight: FontWeight.w700),
            )
          else
            Text.rich(TextSpan(children: _inline(raw)), style: style),
      ],
    );
  }
}
