/// Adresse de lecture d'un enregistrement (flux HTTP avec `Range`) et en-têtes
/// d'authentification à joindre à chaque requête du lecteur.
class MediaSource {
  final Uri url;
  final Map<String, String> headers;

  const MediaSource(this.url, {this.headers = const {}});
}
