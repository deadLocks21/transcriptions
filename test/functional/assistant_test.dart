import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/infrastructure/playback/playback_progress_store.dart';
import 'package:transcriptions/infrastructure/providers/playback_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/settings/shared_prefs_settings_repository.dart';
import 'package:transcriptions/main.dart';
import 'package:transcriptions/ui/pages/assistant/answer_text.widget.dart';
import 'package:transcriptions/ui/pages/call_detail/call_detail.page.dart';

import '../support/demo_session.dart';

Future<ProviderContainer> _pump(WidgetTester tester, Size size) async {
  await initializeDateFormatting('fr');
  final container = ProviderContainer(
    overrides: [
      settingsRepositoryProvider.overrideWithValue(InMemorySettingsRepository(const ApiSettings(baseUrl: 'memory'))),
      sessionRepositoryProvider.overrideWithValue(demoSessionRepository()),
      callsRepositoryProvider.overrideWithValue(InMemoryCallsRepository()),
      playbackProgressRepositoryProvider.overrideWithValue(InMemoryPlaybackProgress()),
    ],
  );
  await bootstrap(container);
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TranscriptionsApp()));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return container;
}

/// Texte affiché et portions cliquables d'une réponse.
(String, List<TextSpan>) _spans(WidgetTester tester) {
  final links = <TextSpan>[];
  final text = StringBuffer();
  for (final rich in tester.widgetList<RichText>(
    find.descendant(of: find.byType(AnswerText), matching: find.byType(RichText)),
  )) {
    rich.text.visitChildren((span) {
      if (span is TextSpan) {
        text.write(span.text ?? '');
        if (span.recognizer != null) links.add(span);
      }
      return true;
    });
    text.write('\n');
  }
  return ('$text', links);
}

void main() {
  for (final (name, size) in [('ordinateur', const Size(1200, 900)), ('téléphone', const Size(375, 700))]) {
    testWidgets('$name : poser une question, ouvrir la réplique citée', (tester) async {
      final container = await _pump(tester, size);
      await tester.tap(find.byTooltip('Interroger mes appels'));
      await tester.pumpAndSettle();
      expect(find.text('Interrogez vos appels'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Budget ?');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Recherche « Budget ? »'), findsOneWidget);
      expect(find.byTooltip('Arrêter'), findsOneWidget);

      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      final (text, links) = _spans(tester);
      expect(text, contains('Réponse simulée (mode démo).'));
      expect(text, isNot(contains('call:')));
      expect(find.byTooltip('Envoyer'), findsOneWidget);

      await tester.tapOnText(find.textRange.ofSubstring('Appel client Dupont, 00:05'));
      expect(links, hasLength(1));
      await tester.pumpAndSettle();
      expect(tester.widget<CallDetailPage>(find.byType(CallDetailPage)).startAt, const Duration(seconds: 5));

      // Retour : la conversation est toujours là.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Budget ?'), findsOneWidget);
      await tester.tap(find.byTooltip('Nouvelle conversation'));
      await tester.pumpAndSettle();
      expect(find.text('Interrogez vos appels'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await tester.pump();
    });
  }

  testWidgets('citations : crochets dans le titre, lien en cours d’écriture, lien externe inerte', (tester) async {
    final opened = <CallCitation>[];
    Future<(String, List<TextSpan>)> render(String text) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AnswerText(text, onCitation: opened.add)),
        ),
      );
      return _spans(tester);
    }

    final (text, links) = await render('Vu dans [[Acme] Point, 1:02:03](call:abc-1?t=1:02:03) et [Suivi](call:def).');
    expect(text.trim(), 'Vu dans [Acme] Point, 1:02:03 et Suivi.');
    expect(links, hasLength(2));
    await tester.tapOnText(find.textRange.ofSubstring('Point'));
    await tester.tapOnText(find.textRange.ofSubstring('Suivi'));
    expect(opened, [
      (callId: 'abc-1', at: const Duration(hours: 1, minutes: 2, seconds: 3)),
      (callId: 'def', at: null),
    ]);

    for (final partial in [
      'Vu dans [Point',
      'Vu dans [Point]',
      'Vu dans [Point](call:abc-',
      'Vu dans [Point](call:abc?t=1',
    ]) {
      expect((await render(partial)).$1.trim(), 'Vu dans Point');
    }
    expect((await render('[clic](https://exemple.test)')).$2, isEmpty);
  });
}
