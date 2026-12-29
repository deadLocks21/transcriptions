# Architecture — transcriptions (Flutter)

Architecture **hexagonale, layer-first**, comme `motorz` / `songbook-app` / `kidflix`, en version
allégée (l'app est petite).

```
UI → Application → Domain ← Infrastructure
```

1. **Domain** (`lib/core/domain/`) — Dart pur.
   - `model/` : `Session` (`User`, `Device`), `PhoneNumber` (mobile FR → E.164), `Call` (+ étapes `CallStep`/`StepState`), `DiarizationReport` (mapping des voix,
     incohérences, énoncés), `MediaFile` (fichier lu en flux, abstrait), `UploadRequest`/`UploadTask`,
     `ApiSettings`, `ServerInfo`, `ChatMessage`/`AssistantEvent`.
   - `services/` : ports `AuthRepository`, `SessionRepository`, `CallsRepository`, `SettingsRepository`,
     `AssistantRepository` (question → flux d'événements).
   - `exceptions/` : `AuthException` (codes d'erreur de l'API traduits).
2. **Application** (`lib/core/application/`) — Dart pur.
   - `session_state.dart` : machine d'états `Anonymous → OtpRequested → Authenticated →
     SessionExpired` (comme motorz), qui pilote la redirection du router.
   - `usecases/upload_call.usecase.dart` : déclarer l'appel puis envoyer le fichier en flux.
   - `services/participants.service.dart` : saisie des participants, titre suggéré, détection Meet.
3. **Infrastructure** (`lib/infrastructure/`) — seul lieu de Riverpod.
   - `auth/` : `DioAuthRepository` (`/auth/request-otp`, `/auth/verify-otp`, `/auth/logout`),
     `InMemoryAuthRepository` (mode démo : 06 12 34 56 78, code `000000`).
   - `session/` : session (JWT + compte + identifiant d'appareil) dans `shared_preferences`.
   - `api/` : `DioCallsRepository` + mappers JSON écrits à la main (snake_case ↔ enums) ;
     `DioAssistantRepository` lit la réponse en flux (SSE). Sur web, le navigateur ne la livre à Dio
     qu'une fois complète.
   - `memory/` : `InMemoryCallsRepository`, `InMemoryAssistantRepository` (mode démo + tests).
   - `files/` : `XFileMediaFile` (sélecteur / glisser-déposer, signets de sécurité macOS).
   - `settings/` (URL du serveur), `http/` (JWT + `X-Device-Id` sur chaque requête ; un
     `401 invalid_token` fait expirer la session, qui renvoie seule un code au même numéro).
   - `providers/` : `@riverpod` (codegen) — réglages, session (`SessionController`), client, liste/détail **rafraîchis toutes
     les 2 s tant qu'un appel est en cours**, file d'uploads avec progression,
     conversation avec l'assistant (`AssistantChat`, en mémoire seulement).
4. **UI** (`lib/ui/`) — `pages/{assistant,auth,home,call_detail,settings}`, `widgets/`, `router/`
   (go_router, redirection vers la connexion hors session), `theme/`.

## Écarts assumés par rapport à motorz

- **Pas de couche DTO** : les modèles du domaine sont immuables et lus directement par l'UI.
- **Pas d'offline-first** : l'état fait foi côté serveur (le traitement y a lieu) ; l'app suit.
- **Connexion identique** (mobile + code SMS, session liée à l'appareil), sans biométrie ni
  inscription. Chacun voit ses appels et dossiers, et ceux des dossiers qu'on lui partage, en
  lecture seule (`Folder.isOwner`, `Call.isOwner` : actions masquées).

## Règles

- Imports absolus (`package:transcriptions/...`).
- Modèles écrits à la main ; `build_runner` uniquement pour Riverpod.
- Chaque port a une impl réelle **et** une impl mémoire (tests, mode démo).
- macOS : cible 12.0, droits `network.client`, `files.user-selected.read-only`,
  `files.bookmarks.app-scope` (fichiers déposés hors bac à sable).
