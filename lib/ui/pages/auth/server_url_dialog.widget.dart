import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';

/// URL du serveur, réglée depuis l'écran de connexion (seul endroit : une fois
/// connecté, on ne change plus de serveur sans se déconnecter).
Future<void> showServerUrlDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _ServerUrlDialog());

class _ServerUrlDialog extends ConsumerStatefulWidget {
  const _ServerUrlDialog();

  @override
  ConsumerState<_ServerUrlDialog> createState() => _ServerUrlDialogState();
}

class _ServerUrlDialogState extends ConsumerState<_ServerUrlDialog> {
  late final TextEditingController _url;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _url = TextEditingController(text: ref.read(apiSettingsControllerProvider).value?.baseUrl ?? '');
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  /// `GET /health` : la seule route publique qui prouve que c'est bien l'API.
  /// Un serveur muet n'empêche pas d'enregistrer, on le signale seulement.
  Future<String> _probe(String url) async {
    final dio = Dio(BaseOptions(baseUrl: url, connectTimeout: const Duration(seconds: 6)));
    try {
      final res = await dio.get<dynamic>('/health');
      final data = res.data;
      return data is Map && data['status'] == 'ok'
          ? 'Serveur enregistré.'
          : 'Enregistré, mais ce serveur ne répond pas comme l’API Transcriptions.';
    } on DioException catch (e) {
      return e.response == null
          ? 'Enregistré, mais ce serveur est injoignable.'
          : 'Enregistré, mais ce serveur ne répond pas comme l’API Transcriptions.';
    } finally {
      dio.close();
    }
  }

  Future<void> _save([String? value]) async {
    final url = normalizeBaseUrl(value ?? _url.text);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    String message;
    if (url.isEmpty) return;
    if (url == 'memory') {
      message = 'Mode démo : 06 12 34 56 78, code 000000.';
    } else {
      setState(() => _checking = true);
      message = await _probe(url);
      if (!mounted) return;
    }
    await ref.read(apiSettingsControllerProvider.notifier).save(ApiSettings(baseUrl: url));
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AlertDialog(
      title: const Text('Serveur'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'URL de l’API, préfixe de chemin compris. « memory » = mode démo sans serveur.',
            style: TextStyle(color: colors.muted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('serverUrlField'),
            controller: _url,
            enabled: !_checking,
            autocorrect: false,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'URL de l’API',
              hintText: 'https://transcriptions.example.fr/api',
            ),
            onSubmitted: (_) => _save(),
          ),
          if (_checking) ...[
            const SizedBox(height: 16),
            Row(children: [
              const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Text('Vérification du serveur…', style: TextStyle(color: colors.muted, fontSize: 13)),
            ]),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: _checking ? null : () => _save('memory'), child: const Text('Mode démo')),
        TextButton(onPressed: _checking ? null : () => Navigator.of(context).pop(), child: const Text('Annuler')),
        FilledButton(
          key: const Key('saveServerUrlButton'),
          onPressed: _checking ? null : _save,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
