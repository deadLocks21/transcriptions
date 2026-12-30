import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/utils/format.dart';

/// Libellé et rôle de chaque usage réglable.
const _usages = {
  ModelKind.assistant: ('Assistant', 'Questions posées sur les appels'),
  ModelKind.vision: ('Diarisation vidéo', 'Qui parle sur les images des réunions Meet'),
  ModelKind.titles: ('Titres proposés', 'Au renommage, d’après la transcription'),
};

/// Modèles Claude du serveur : un champ par usage, vide pour revenir à son `.env`.
class ModelsSection extends ConsumerStatefulWidget {
  const ModelsSection({super.key});

  @override
  ConsumerState<ModelsSection> createState() => _ModelsSectionState();
}

class _ModelsSectionState extends ConsumerState<ModelsSection> {
  final _controllers = {for (final kind in ModelKind.values) kind: TextEditingController()};

  /// Réglage reçu du serveur ; null tant qu'il n'est pas arrivé.
  ServerModels? _models;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      _show(await ref.read(serverModelsProvider.future));
    } catch (e) {
      if (mounted) setState(() => _error = 'Modèles illisibles : ${toApiException(e)}');
    }
  }

  /// Remplit les champs avec le réglage en vigueur (référence des changements).
  void _show(ServerModels models) {
    if (!mounted) return;
    for (final kind in ModelKind.values) {
      _controllers[kind]!.text = models[kind].value;
    }
    setState(() => _models = models);
  }

  /// Champs modifiés ; un champ vidé revient au `.env` du serveur.
  Map<ModelKind, String> get _changes => {
        for (final kind in ModelKind.values)
          if (_controllers[kind]!.text.trim() != (_models?[kind].value ?? '')) kind: _controllers[kind]!.text.trim(),
      };

  Future<void> _save() async {
    final changes = _changes;
    if (_saving || changes.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref.read(callsRepositoryProvider).updateServerModels(changes);
      ref.invalidate(serverModelsProvider);
      // La page annonce le modèle de diarisation dans l'état du serveur.
      ref.invalidate(serverInfoProvider);
      _show(saved);
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Modèles enregistrés')));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Enregistrement refusé : ${toApiException(e)}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = Theme.of(context).textTheme;
    final models = _models;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Modèles Claude', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        Text(
          'Un seul réglage, partagé par tous les comptes et pris en compte dès la demande suivante. '
          'Un champ vide revient au modèle réglé sur le serveur. Le niveau d’effort, lui, reste dans son .env.',
          style: TextStyle(color: colors.muted),
        ),
        const SizedBox(height: 12),
        if (models == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: _error == null
                ? const LinearProgressIndicator()
                : Text(_error!, style: TextStyle(color: colors.danger)),
          )
        else ...[
          for (final kind in ModelKind.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                key: Key('model-${kind.name}'),
                controller: _controllers[kind],
                enabled: !_saving,
                maxLength: 64,
                decoration: InputDecoration(
                  labelText: _usages[kind]!.$1,
                  helperText: '${_usages[kind]!.$2} · serveur : ${models[kind].fallback}',
                  helperMaxLines: 2,
                  counterText: '',
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _save(),
              ),
            ),
          if (_error != null) ...[
            Text(_error!, style: TextStyle(color: colors.danger)),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              FilledButton(
                onPressed: _changes.isEmpty || _saving ? null : _save,
                child: _saving
                    ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Enregistrer'),
              ),
              const SizedBox(width: 12),
              if (models.updatedAt != null)
                Expanded(
                  child: Text(
                    'Modifié${models.updatedBy == null ? '' : ' par ${models.updatedBy}'} le ${formatDate(models.updatedAt!)}',
                    style: TextStyle(color: colors.muted),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
