# transcriptions (app)

App Flutter de **Transcriptions** : glisser-déposer des enregistrements d'appels, suivre leur
traitement (kDrive, Dovetail, diarisation vidéo Meet) et valider une diarisation douteuse.

## Lancer

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # codegen Riverpod
flutter run -d macos --dart-define=API_BASE_URL=http://localhost:3001
```

L'app s'ouvre sur la **connexion par numéro de mobile** : un code à 6 chiffres arrive par SMS
(comptes créés côté serveur avec `bun run user:create`, pas d'inscription dans l'app). En dev,
avec `SMS_TRANSPORT=console` côté API, le code s'affiche dans les logs de l'API.

Sans `--dart-define`, l'URL du serveur se règle depuis l'écran de connexion (icône serveur).
`memory` comme URL = **mode démo** sans serveur (06 12 34 56 78, code `000000` ; données
simulées, dont un appel « À valider »).

Sur web, l'API est attendue sur le même hôte sous `/api` (sinon `--dart-define=API_BASE_URL`).

## Tests

```bash
flutter analyze
flutter test        # mappers JSON, session/OTP, connexion, accueil + validation de diarisation (mode mémoire)
```

Voir [ARCHITECTURE.md](ARCHITECTURE.md).
