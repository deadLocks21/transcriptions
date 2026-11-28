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

Flutter **3.41.7** (même version que la CI, cf. `FLUTTER_VERSION` dans `.github/workflows/release.yml`).

## Tests

```bash
flutter analyze
flutter test        # mappers JSON, session/OTP, connexion, accueil + validation de diarisation (mode mémoire)
```

Voir [ARCHITECTURE.md](ARCHITECTURE.md).

## Icônes

Sources dans `assets/icon/` : `app_icon.svg` (icône pleine, onde → texte sur fond ardoise) et
`app_icon_foreground.svg` (premier plan de l'icône adaptative Android, sans fond, déjà réduit dans
la zone sûre), rendus en PNG 1024 px. Après modification :

```sh
for n in app_icon app_icon_foreground; do rsvg-convert -w 1024 -h 1024 assets/icon/$n.svg -o assets/icon/$n.png; done
dart run flutter_launcher_icons
```

L'outil passe aussi `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` à `AppIcon` dans
`ios/Runner.xcodeproj/project.pbxproj` : remettre `YES` avant de commiter.

## Release

Même architecture que `kidflix`, `songbook`, `motorz` et `lecoteaufleuri`. Commits
**conventionnels** (`feat:`, `fix:`, …) sur `main` → tout le reste est automatique :

1. **GitLab CI** (`.gitlab-ci.yml`) :
   - `semantic-release` calcule la version depuis les commits, bumpe `version:` dans
     `pubspec.yaml`, commite `chore(release): X.Y.Z` (changelog dans le corps) et pousse le tag
     `vX.Y.Z` ;
   - `mirror-to-github` (stage `.post`) repousse branches et tags vers le miroir
     [`deadLocks21/transcriptions-app`](https://github.com/deadLocks21/transcriptions-app).
2. **GitHub Actions** (`.github/workflows/release.yml`), sur le tag `v*` mirroré :
   - `prepare` : version lue dans le tag ; refus de continuer sans `API_BASE_URL` en HTTPS ;
   - builds signés iOS, Android, macOS, Windows et Linux ;
   - `build-gate` puis GitHub Release (changelog du commit `chore(release)` ; APK, .zip Windows,
     AppImage) → Play Store (piste internal) et TestFlight (iOS + macOS, testeurs internes).

Un build raté laisse le tag en place : on corrige, puis on relance (« Re-run failed jobs ») ou on
pousse un `fix:` qui produit la version suivante. `workflow_dispatch` relance le pipeline à la main
sur la version de `pubspec.yaml`, la release prenant alors un nom `dispatch-v…`.

Les textes « What's New » des stores sont dans `release_notes.json` (TestFlight) et
`release_notes_android.json` (Play Store).

### Configuration à faire une fois

**GitLab** — Settings → CI/CD → Variables :

| Variable | Contenu |
|---|---|
| `GITLAB_TOKEN` | Project Access Token (`deadLocks21-transcriptions1/app`, Settings → Access Tokens), scope `write_repository`, rôle Maintainer (masqué) — pousse le commit de release et le tag. Si `main` ou les tags `v*` sont protégés, autoriser ce rôle à y pousser. |
| `GITHUB_TOKEN` | PAT GitHub (masqué) avec écriture sur `deadLocks21/transcriptions-app` |

**GitHub** (`deadLocks21/transcriptions-app`) — Settings → Secrets and variables → Actions :

| Secret | Contenu |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | keystore upload (.jks) encodé base64 |
| `ANDROID_KEYSTORE_PASSWORD` · `ANDROID_KEY_ALIAS` · `ANDROID_KEY_PASSWORD` | accès à la clé upload |
| `GCLOUD_SERVICE_ACCOUNT_CREDENTIALS` | JSON du compte de service Google Play |
| `APP_STORE_CONNECT_KEY_IDENTIFIER` · `APP_STORE_CONNECT_ISSUER_ID` · `APP_STORE_CONNECT_PRIVATE_KEY` | clé API App Store Connect |
| `CERTIFICATE_PRIVATE_KEY` | clé privée du certificat Apple Distribution |
| `MAC_INSTALLER_CERTIFICATE_P12_BASE64` · `MAC_INSTALLER_CERTIFICATE_PASSWORD` | certificat « 3rd Party Mac Developer Installer » |

| Variable | Contenu |
|---|---|
| `API_BASE_URL` | Origine HTTPS de l'API de prod, injectée dans tous les builds (`--dart-define`). Absente ou non HTTPS → le job `prepare` échoue plutôt que de publier une app sans serveur par défaut. |

**Stores** : créer l'app `fr.dtfh.transcriptions` dans App Store Connect (plateformes iOS + macOS)
et reporter son Apple ID dans `APP_STORE_APPLE_ID` (en dur dans le workflow). La créer aussi dans
la Play Console (un premier AAB peut devoir être uploadé à la main).

En local, sans `android/key.properties`, le build release Android est signé avec la clé debug.
