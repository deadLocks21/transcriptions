import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/domain/model/phone_number.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/infrastructure/providers/watch_providers.dart';
import 'package:transcriptions/ui/pages/settings/folders_section.widget.dart';
import 'package:transcriptions/ui/pages/settings/models_section.widget.dart';
import 'package:transcriptions/ui/pages/settings/watched_folders_section.widget.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/utils/format.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text('Il faudra un nouveau code SMS pour se reconnecter sur cet appareil.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Se déconnecter')),
        ],
      ),
    );
    // Le router renvoie vers la connexion dès que la session tombe.
    if (ok ?? false) await ref.read(sessionControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final session = ref.watch(currentSessionProvider);
    final settings = ref.watch(apiSettingsControllerProvider).value;
    final info = ref.watch(serverInfoProvider).value;
    final phone = session == null || !PhoneNumber.isValid(session.user.phoneNumber)
        ? session?.user.phoneNumber
        : PhoneNumber.parse(session.user.phoneNumber).display;

    return Scaffold(
      appBar: AppBar(title: const Text('Réglages')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Compte', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text(session?.user.fullName ?? '—'),
                subtitle: Text(phone ?? ''),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.dns_outlined),
                title: Text(settings?.isMemory ?? false ? 'Mode démo (sans serveur)' : settings?.baseUrl ?? ''),
                subtitle: info == null
                    ? null
                    : Text(
                        [
                          info.fakeIntegrations ? 'Intégrations simulées.' : 'kDrive + Dovetail configurés.',
                          info.meetDiarization
                              ? 'Diarisation vidéo Meet active (${info.visionModel}).'
                              : 'Diarisation vidéo Meet inactive.',
                          'Taille max : ${formatBytes(info.maxUploadBytes)}.',
                        ].join(' '),
                        style: TextStyle(color: colors.muted),
                      ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('logoutButton'),
                  onPressed: () => _logout(context, ref),
                  icon: const Icon(Icons.logout),
                  label: const Text('Se déconnecter'),
                ),
              ),
              const Divider(height: 48),
              const ModelsSection(),
              const Divider(height: 48),
              const FoldersSection(),
              if (ref.watch(recordingSourceProvider).supported) ...[
                const Divider(height: 48),
                const WatchedFoldersSection(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
