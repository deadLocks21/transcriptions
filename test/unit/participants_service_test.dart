import 'package:flutter_test/flutter_test.dart';
import 'package:transcriptions/core/application/services/participants.service.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';

void main() {
  test('parseParticipants', () {
    expect(parseParticipants('Camille Martin, Bruno ;Inès\n, Camille Martin'), ['Camille Martin', 'Bruno', 'Inès']);
  });

  test('suggestedTitle retire extension et date Meet', () {
    expect(suggestedTitle('Entretien Camille (2026-11-14 10:03 GMT+1).mp4'), 'Entretien Camille');
    expect(suggestedTitle('appel_client.m4a'), 'appel client');
  });

  test('looksLikeMeetRecording', () {
    expect(looksLikeMeetRecording('abc-defg-hij (2026-03-02 14:05 GMT+01:00).mp4'), isTrue);
    expect(looksLikeMeetRecording('demo.mp4'), isFalse);
  });

  test('normalizeBaseUrl', () {
    expect(normalizeBaseUrl('transcriptions.example.fr/api/'), 'https://transcriptions.example.fr/api');
    expect(normalizeBaseUrl('localhost:3000'), 'http://localhost:3000');
    expect(normalizeBaseUrl('memory'), 'memory');
  });
}
