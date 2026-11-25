# Architecture — transcriptions (Flutter)

Architecture **hexagonale, layer-first**, comme `motorz` / `songbook-app` / `kidflix`, en version
allégée (l'app est petite).

```
UI → Application → Domain ← Infrastructure
```

1. **Domain** (`lib/core/domain/`) — Dart pur.
   - `model/` : `Call` (+ étapes `CallStep`/`StepState`), `DiarizationReport` (mapping des voix,
     incohérences, énoncés), `MediaFile` (fichier lu en flux, abstrait), `UploadRequest`/`UploadTask`,
     `ApiSettings`, `ServerInfo`.
   - `services/` : ports `CallsRepository`, `SettingsRepository`.
2. **Application** (`lib/core/application/`) — Dart pur.
   - `usecases/upload_call.usecase.dart` : déclarer l'appel puis envoyer le fichier en flux.
   - `services/participants.service.dart` : saisie des participants, titre suggéré, détection Meet.
3. **Infrastructure** (`lib/infrastructure/`) — seul lieu de Riverpod.
   - `api/` : `DioCallsRepository` + mappers JSON écrits à la main (snake_case ↔ enums).
   - `memory/` : `InMemoryCallsRepository` (mode démo + tests).
   - `files/` : `XFileMediaFile` (sélecteur / glisser-déposer, signets de sécurité macOS).
   - `settings/`, `http/` (jeton Bearer, erreurs `{ error: { code } }`).
   - `providers/` : `@riverpod` (codegen) — réglages, client, liste/détail **rafraîchis toutes
     les 2 s tant qu'un appel est en cours**, file d'uploads avec progression.
4. **UI** (`lib/ui/`) — `pages/{home,call_detail,settings}`, `widgets/`, `router/` (go_router,
   redirection vers Réglages tant que la connexion n'est pas configurée), `theme/`.

## Écarts assumés par rapport à motorz

- **Pas de couche DTO** : les modèles du domaine sont immuables et lus directement par l'UI.
- **Pas d'offline-first** : l'état fait foi côté serveur (le traitement y a lieu) ; l'app suit.
- **Pas d'OTP** : un jeton unique partagé (outil mono-utilisateur), stocké dans les préférences.

## Règles

- Imports absolus (`package:transcriptions/...`).
- Modèles écrits à la main ; `build_runner` uniquement pour Riverpod.
- Chaque port a une impl réelle **et** une impl mémoire (tests, mode démo).
- macOS : cible 12.0, droits `network.client`, `files.user-selected.read-only`,
  `files.bookmarks.app-scope` (fichiers déposés hors bac à sable).
