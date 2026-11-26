# transcriptions (app)

App Flutter de **Transcriptions** : glisser-déposer des enregistrements d'appels, suivre leur
traitement (kDrive, Dovetail, diarisation vidéo Meet) et valider une diarisation douteuse.

## Lancer

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # codegen Riverpod
flutter run -d macos --dart-define=API_BASE_URL=http://localhost:3001 --dart-define=API_TOKEN=…
```

Sans `--dart-define`, l'app s'ouvre sur les **Réglages** (URL de l'API + jeton). `memory` comme
URL = **mode démo** sans serveur (données simulées, dont un appel « À valider »).

Sur web, l'API est attendue sur le même hôte sous `/api` (sinon `--dart-define=API_BASE_URL`).

## Tests

```bash
flutter analyze
flutter test        # mappers JSON, helpers, accueil + validation de diarisation (mode mémoire)
```

Voir [ARCHITECTURE.md](ARCHITECTURE.md).
