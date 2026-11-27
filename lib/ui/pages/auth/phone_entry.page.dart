import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/domain/exceptions/auth_exception.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/ui/pages/auth/auth_error_message.dart';
import 'package:transcriptions/ui/pages/auth/server_url_dialog.widget.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';

/// Saisie du numéro de mobile → envoi d'un code par SMS. Connexion à un compte
/// existant seulement : les comptes se créent côté serveur.
class PhoneEntryPage extends ConsumerStatefulWidget {
  const PhoneEntryPage({super.key});

  @override
  ConsumerState<PhoneEntryPage> createState() => _PhoneEntryPageState();
}

class _PhoneEntryPageState extends ConsumerState<PhoneEntryPage> {
  final _phone = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      // La redirection vers la saisie du code est faite par le router.
      await ref.read(sessionControllerProvider.notifier).requestOtp(_phone.text);
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(authErrorMessage(e.code))));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final settings = ref.watch(apiSettingsControllerProvider).value;
    final configured = settings?.isConfigured ?? false;
    final demo = settings?.isMemory ?? false;

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            key: const Key('serverSettingsButton'),
            tooltip: 'Serveur',
            onPressed: () => showServerUrlDialog(context),
            icon: const Icon(Icons.dns_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Transcriptions',
                      textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Connectez-vous avec votre numéro de mobile.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.muted),
                  ),
                  const SizedBox(height: 32),
                  if (!configured) ...[
                    Text('Aucun serveur configuré.', style: TextStyle(color: colors.warning)),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => showServerUrlDialog(context),
                      icon: const Icon(Icons.dns_outlined),
                      label: const Text('Configurer le serveur'),
                    ),
                    const SizedBox(height: 24),
                  ],
                  TextField(
                    key: const Key('phoneField'),
                    controller: _phone,
                    enabled: configured,
                    keyboardType: TextInputType.phone,
                    autofocus: configured,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 +.]'))],
                    decoration: const InputDecoration(labelText: 'Numéro de mobile', hintText: '06 12 34 56 78'),
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    demo
                        ? 'Mode démo : 06 12 34 56 78, puis le code 000000.'
                        : 'Un code de connexion vous est envoyé par SMS.',
                    style: TextStyle(color: colors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const Key('requestOtpButton'),
                    onPressed: _loading || !configured ? null : _submit,
                    child: _loading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Recevoir le code'),
                  ),
                  if (configured && !demo) ...[
                    const SizedBox(height: 16),
                    Text(settings!.baseUrl,
                        textAlign: TextAlign.center, style: TextStyle(color: colors.muted, fontSize: 12)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
