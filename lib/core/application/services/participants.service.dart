/// Découpe la saisie libre des participants (« Camille, Bruno ; Inès »).
List<String> parseParticipants(String raw) => raw
    .split(RegExp(r'[,;\n]'))
    .map((s) => s.trim())
    .where((s) => s.isNotEmpty)
    .toSet()
    .toList();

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
