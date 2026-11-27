import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/application/session_state.dart';
import 'package:transcriptions/core/domain/exceptions/auth_exception.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/ui/pages/auth/auth_error_message.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';

/// Saisie du code reçu par SMS. Six chiffres saisis → vérification immédiate.
class OtpVerifyPage extends ConsumerStatefulWidget {
  const OtpVerifyPage({super.key});

  @override
  ConsumerState<OtpVerifyPage> createState() => _OtpVerifyPageState();
}

class _OtpVerifyPageState extends ConsumerState<OtpVerifyPage> {
  final _code = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _show(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    if (_loading || _code.text.length != 6) return;
    setState(() => _loading = true);
    try {
      await ref.read(sessionControllerProvider.notifier).verifyOtp(_code.text);
    } on AuthException catch (e) {
      _code.clear();
      _show(authErrorMessage(e.code));
    } catch (_) {
      _show(authErrorMessage(AuthErrorCode.unknown));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend(String phone) async {
    try {
      await ref.read(sessionControllerProvider.notifier).requestOtp(phone);
      _show('Nouveau code envoyé.');
    } on AuthException catch (e) {
      _show(authErrorMessage(e.code));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final state = ref.watch(sessionControllerProvider);
    final phone = switch (state) {
      OtpRequested(:final phone) => phone,
      SessionExpired(:final phone) => phone,
      _ => null,
    };
    // Session expirée : le SMS part tout seul, rien à saisir avant la confirmation d'envoi.
    final sending = state is SessionExpired && state.error == null;
    final resendError = state is SessionExpired ? state.error : null;
    final expiredNotice =
        state is SessionExpired || (state is OtpRequested && state.reason == OtpReason.sessionExpired);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Changer de numéro',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => ref.read(sessionControllerProvider.notifier).cancel(),
        ),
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
                  Text('Code reçu par SMS', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Text(
                    phone == null ? '' : (sending ? 'Envoi au ${phone.display}…' : 'Envoyé au ${phone.display}'),
                    style: TextStyle(color: colors.muted),
                  ),
                  if (expiredNotice) ...[
                    const SizedBox(height: 16),
                    Container(
                      key: const Key('sessionExpiredBanner'),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: colors.warning.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(children: [
                        Icon(Icons.lock_clock_outlined, size: 18, color: colors.warning),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            resendError != null
                                ? 'Votre session a expiré. ${authErrorMessage(resendError)}'
                                : 'Votre session a expiré : un nouveau code vous est envoyé.',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ]),
                    ),
                  ],
                  const SizedBox(height: 28),
                  TextField(
                    key: const Key('otpField'),
                    controller: _code,
                    enabled: state is OtpRequested && !_loading,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 28, letterSpacing: 8),
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(counterText: '', hintText: '••••••'),
                    onChanged: (v) {
                      if (v.length == 6) _submit();
                    },
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 16),
                  if (resendError != null)
                    FilledButton(
                      key: const Key('retryExpiredOtpButton'),
                      onPressed: () => ref.read(sessionControllerProvider.notifier).retryExpiredOtp(),
                      child: const Text('Réessayer'),
                    )
                  else
                    FilledButton(
                      key: const Key('verifyOtpButton'),
                      onPressed: _loading || sending ? null : _submit,
                      child: _loading || sending
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Se connecter'),
                    ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _loading || state is! OtpRequested ? null : () => _resend(phone!.e164),
                    child: const Text('Renvoyer un code'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
