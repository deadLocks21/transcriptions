import 'package:transcriptions/core/domain/model/call.dart';

/// Découpe la saisie libre des participants (« Camille, Bruno ; Inès »).
List<String> parseParticipants(String raw) => cleanParticipants(raw.split(RegExp(r'[,;\n]')));

const _accented = 'àáâãäåçèéêëìíîïñòóôõöøùúûüýÿ';
const _plain = 'aaaaaaceeeeiiiinoooooouuuuyy';

/// Forme de comparaison : minuscules, sans accents, espaces compactés.
String searchKey(String s) => s
    .toLowerCase()
    .split('')
    .map((c) {
      final i = _accented.indexOf(c);
      return i < 0 ? c : _plain[i];
    })
    .join()
    .replaceAll('æ', 'ae')
    .replaceAll('œ', 'oe')
    .replaceAll('ß', 'ss')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Espaces compactés, vides retirés, doublons écartés à la casse / aux accents
/// près (la première graphie gagne) — même règle que le serveur.
List<String> cleanParticipants(Iterable<String> names) {
  final seen = <String>{};
  final out = <String>[];
  for (final raw in names) {
    final name = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (name.isEmpty || !seen.add(searchKey(name))) continue;
    out.add(name);
  }
  return out;
}

/// Vrai si chaque mot de [query] figure dans le titre, un participant, le nom
/// de fichier ou l'un des [folderNames] (« camille ines » → les points où
/// Camille ET Inès étaient).
bool callMatches(Call call, String query, {Iterable<String> folderNames = const []}) {
  final words = searchKey(query).split(' ').where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final haystack =
      searchKey([call.title, ...call.participants, call.originalFilename, ...folderNames].join(' \u0000 '));
  return words.every(haystack.contains);
}

/// Participants déjà saisis sur les appels, du plus fréquent au plus rare
/// (suggestions pour garder une graphie unique et faciliter la recherche).
List<String> knownParticipants(Iterable<Call> calls) {
  final counts = <String, int>{};
  final spelling = <String, String>{};
  for (final call in calls) {
    for (final name in call.participants) {
      final key = searchKey(name);
      spelling.putIfAbsent(key, () => name);
      counts[key] = (counts[key] ?? 0) + 1;
    }
  }
  final keys = counts.keys.toList()
    ..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : a.compareTo(b);
    });
  return [for (final k in keys) spelling[k]!];
}

/// Titre proposé à partir du nom de fichier (sans extension ni date Meet).
String suggestedTitle(String filename) {
  var base = filename.replaceFirst(RegExp(r'\.[A-Za-z0-9]{1,5}$'), '');
  base = base.replaceFirst(RegExp(r'\s*\(\d{4}-\d{2}-\d{2}[ T]\d{1,2}[:h.]\d{2}[^)]*\)'), '');
  base = base.replaceFirst(RegExp(r'\s*-\s*(Recording|Enregistrement)\s*$', caseSensitive: false), '');
  return base.replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Indice « enregistrement Google Meet » d'après le nom de fichier.
bool looksLikeMeetRecording(String filename) =>
    RegExp(r'\b[a-z]{3}-[a-z]{4}-[a-z]{3}\b').hasMatch(filename) ||
    RegExp(r'\(\d{4}-\d{2}-\d{2}[ T]\d{1,2}[:h.]\d{2}\s*(GMT|UTC)').hasMatch(filename);
