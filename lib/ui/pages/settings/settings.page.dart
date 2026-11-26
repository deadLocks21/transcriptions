import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/infrastructure/api/dio_calls_repository.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/providers/watch_providers.dart';
import 'package:transcriptions/ui/pages/settings/folders_section.widget.dart';
import 'package:transcriptions/ui/pages/settings/watched_folders_section.widget.dart';
import 'package:transcriptions/ui/router/app_router.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/utils/format.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final _url = TextEditingController();
  final _token = TextEditingController();
  bool _loaded = false;
  bool _testing = false;
  bool _obscure = true;
  String? _result;
  bool _ok = false;

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  ApiSettings get _current => ApiSettings(baseUrl: normalizeBaseUrl(_url.text), token: _token.text.trim());

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _result = null;
    });
    final settings = _current;
    try {
      if (settings.isMemory) {
        _ok = true;
        _result = 'Mode démo : données simulées, rien n’est envoyé.';
      } else {
        final dio = Dio(BaseOptions(baseUrl: settings.baseUrl, connectTimeout: const Duration(seconds: 8)))
          ..interceptors.add(AuthInterceptor(() => settings.token));
        final info = await DioCallsRepository(dio).serverInfo();
        dio.close();
        _ok = true;
        _result = [
          'Connecté.',
          info.fakeIntegrations ? 'Intégrations simulées (FAKE_INTEGRATIONS).' : 'kDrive + Dovetail configurés.',
          info.meetDiarization
              ? 'Diarisation vidéo Meet active (${info.visionModel}).'
              : 'Diarisation vidéo Meet inactive.',
          'Taille max : ${formatBytes(info.maxUploadBytes)}.',
        ].join(' ');
      }
    } catch (e) {
      _ok = false;
      _result = 'Échec : ${toApiException(e)}';
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    await ref.read(apiSettingsControllerProvider.notifier).save(_current);
    if (mounted) context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(apiSettingsControllerProvider);
    if (!_loaded && settings.hasValue) {
      _url.text = settings.value!.baseUrl;
      _token.text = settings.value!.token;
      _loaded = true;
    }
    final colors = context.appColors;
    return Scaffold(
      appBar: AppBar(title: const Text('Réglages')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Connexion au serveur', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                'L’API archive sur kDrive, envoie dans Dovetail et lance la diarisation vidéo.',
                style: TextStyle(color: colors.muted),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _url,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'URL de l’API',
                  hintText: 'https://transcriptions.example.fr/api',
                  helperText: '« memory » pour le mode démo sans serveur',
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _token,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'Jeton (API_TOKEN du serveur)',
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_result != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(_result!, style: TextStyle(color: _ok ? colors.success : colors.danger)),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton(onPressed: _save, child: const Text('Enregistrer')),
                  OutlinedButton.icon(
                    onPressed: _testing ? null : _test,
                    icon: _testing
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.wifi_tethering),
                    label: const Text('Tester la connexion'),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _url.text = 'memory';
                      _token.clear();
                    }),
                    child: const Text('Mode démo'),
                  ),
                ],
              ),
              // Connexion enregistrée requise : les dossiers vivent sur le serveur.
              if (settings.value?.isConfigured ?? false) ...[
                const Divider(height: 48),
                const FoldersSection(),
                if (ref.watch(recordingSourceProvider).supported) ...[
                  const Divider(height: 48),
                  const WatchedFoldersSection(),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
