import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:transcriptions/core/application/session_state.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/session/shared_prefs_session_repository.dart';
import 'package:transcriptions/infrastructure/settings/shared_prefs_settings_repository.dart';
import 'package:transcriptions/main.dart';

import '../support/demo_session.dart';

Future<ProviderContainer> _pump(WidgetTester tester, {required String baseUrl, InMemorySessionRepository? sessions}) async {
  await initializeDateFormatting('fr');
  final container = ProviderContainer(overrides: [
    settingsRepositoryProvider.overrideWithValue(InMemorySettingsRepository(ApiSettings(baseUrl: baseUrl))),
    sessionRepositoryProvider.overrideWithValue(sessions ?? InMemorySessionRepository()),
  ]);
  await bootstrap(container);
  await tester.binding.setSurfaceSize(const Size(1200, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TranscriptionsApp()));
  await tester.pumpAndSettle();
  return container;
}

Future<void> _teardown(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox());
  container.dispose();
  await tester.pump();
}

void main() {
  testWidgets('sans session : écran de connexion ; numéro + code → accueil', (tester) async {
    final sessions = InMemorySessionRepository();
    final container = await _pump(tester, baseUrl: 'memory', sessions: sessions);
    expect(find.text('Connectez-vous avec votre numéro de mobile.'), findsOneWidget);
    expect(find.textContaining('Mode démo : 06 12 34 56 78'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('phoneField')), '06 12 34 56 78');
    await tester.tap(find.byKey(const Key('requestOtpButton')));
    await tester.pumpAndSettle();
    expect(find.text('Code reçu par SMS'), findsOneWidget);
    expect(find.text('Envoyé au 06 12 34 56 78'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('otpField')), '000000');
    await tester.pumpAndSettle();
    expect(find.text('Déposez vos enregistrements d’appels ici'), findsOneWidget);
    expect((await sessions.read())?.user.phoneNumber, '+33612345678');
    await _teardown(tester, container);
  });

  testWidgets('numéro sans compte : message, on reste sur la saisie', (tester) async {
    final container = await _pump(tester, baseUrl: 'memory');
    await tester.enterText(find.byKey(const Key('phoneField')), '07 00 00 00 00');
    await tester.tap(find.byKey(const Key('requestOtpButton')));
    await tester.pump();
    expect(find.textContaining('Aucun compte pour ce numéro'), findsOneWidget);
    expect(container.read(sessionControllerProvider), isA<Anonymous>());
    await _teardown(tester, container);
  });

  testWidgets('mauvais code : message, le champ se vide', (tester) async {
    final container = await _pump(tester, baseUrl: 'memory');
    await tester.enterText(find.byKey(const Key('phoneField')), '0612345678');
    await tester.tap(find.byKey(const Key('requestOtpButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('otpField')), '123456');
    await tester.pump();
    expect(find.text('Code incorrect. Réessayez.'), findsOneWidget);
    expect(container.read(sessionControllerProvider), isA<OtpRequested>());
    await _teardown(tester, container);
  });

  testWidgets('aucun serveur : saisie bloquée, réglage du serveur proposé', (tester) async {
    final container = await _pump(tester, baseUrl: '');
    expect(find.text('Aucun serveur configuré.'), findsOneWidget);
    final button = tester.widget<FilledButton>(find.byKey(const Key('requestOtpButton')));
    expect(button.onPressed, isNull);

    await tester.tap(find.text('Configurer le serveur'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mode démo'));
    await tester.pumpAndSettle();
    expect(container.read(apiSettingsControllerProvider).value?.isMemory, isTrue);
    expect(find.text('Aucun serveur configuré.'), findsNothing);
    await _teardown(tester, container);
  });

  testWidgets('déconnexion depuis les réglages → écran de connexion, session oubliée', (tester) async {
    final sessions = demoSessionRepository();
    final container = await _pump(tester, baseUrl: 'memory', sessions: sessions);
    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();
    expect(find.text('Compte démo'), findsOneWidget);
    expect(find.text('06 12 34 56 78'), findsOneWidget);

    await tester.tap(find.byKey(const Key('logoutButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Se déconnecter'));
    await tester.pumpAndSettle();
    expect(find.text('Connectez-vous avec votre numéro de mobile.'), findsOneWidget);
    expect(await sessions.read(), isNull);
    await _teardown(tester, container);
  });
}
