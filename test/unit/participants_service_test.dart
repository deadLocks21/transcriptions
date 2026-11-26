import 'package:flutter_test/flutter_test.dart';
import 'package:transcriptions/core/application/services/participants.service.dart';
import 'package:transcriptions/infrastructure/memory/in_memory_calls_repository.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';

void main() {
  test('parseParticipants', () {
    expect(parseParticipants('Camille Martin, Bruno ;Inès\n, Camille Martin'), ['Camille Martin', 'Bruno', 'Inès']);
  });

  test('cleanParticipants : doublons à la casse et aux accents près, première graphie gardée', () {
    expect(cleanParticipants(['  Inès  Moreau', 'ines moreau', '', 'Bruno', 'BRUNO']), ['Inès Moreau', 'Bruno']);
  });

  test('searchKey : minuscules, sans accents', () {
    expect(searchKey('  Élodie   Cœur Ça '), 'elodie coeur ca');
  });

  test('callMatches : tous les mots, dans le titre, les participants ou le nom de fichier', () async {
    final calls = await InMemoryCallsRepository().list();
    final dupont = calls.firstWhere((c) => c.title == 'Appel client Dupont').copyWith(participants: ['Inès Moreau', 'Bruno Diaz']);
    expect(callMatches(dupont, ''), isTrue);
    expect(callMatches(dupont, 'ines'), isTrue);
    expect(callMatches(dupont, 'BRUNO ines'), isTrue);
    expect(callMatches(dupont, 'dupont inès'), isTrue);
    expect(callMatches(dupont, 'camille'), isFalse);
    expect(callMatches(dupont, 'ines camille'), isFalse);
  });

  test('knownParticipants : du plus fréquent au plus rare, une graphie par personne', () async {
    final calls = await InMemoryCallsRepository().list();
    final edited = [
      calls[0].copyWith(participants: ['Bruno Diaz', 'Inès Moreau']),
      calls[1].copyWith(participants: ['ines moreau', 'Camille Martin']),
      calls[2].copyWith(participants: ['Inès Moreau']),
    ];
    expect(knownParticipants(edited), ['Inès Moreau', 'Bruno Diaz', 'Camille Martin']);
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
