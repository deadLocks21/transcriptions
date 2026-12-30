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

/// Choix « saisir l'identifiant à la main » dans la liste déroulante.
const _other = '\u0000autre';

/// Modèles Claude du serveur : un choix par usage, pris dans les modèles que le
/// serveur propose — pas de nom à retaper, donc pas de faute de frappe.
class ModelsSection extends ConsumerStatefulWidget {
  const ModelsSection({super.key});

  @override
  ConsumerState<ModelsSection> createState() => _ModelsSectionState();
}

class _ModelsSectionState extends ConsumerState<ModelsSection> {
  /// Modèle réglé pour chaque usage ; vide = celui du serveur (son `.env`).
  final _controllers = {for (final kind in ModelKind.values) kind: TextEditingController()};

  /// Usages passés en saisie libre (« Autre… »).
  final _custom = {for (final kind in ModelKind.values) kind: false};

  /// Réglage reçu du serveur ; null tant qu'il n'est pas arrivé.
  ServerModels? _models;

  /// Réglage en vigueur au dernier chargement, pour savoir ce qui a changé.
  Map<ModelKind, String> _loaded = const {};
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

  /// Affiche le réglage en vigueur (référence des changements à venir).
  void _show(ServerModels models) {
    if (!mounted) return;
    _loaded = {
      // Un usage laissé au serveur est un réglage vide, pas la valeur du `.env` :
      // c'est ce que `PATCH /settings/models` attend pour l'effacer.
      for (final kind in ModelKind.values) kind: models[kind].isDefault ? '' : models[kind].value,
    };
    for (final kind in ModelKind.values) {
      _controllers[kind]!.text = _loaded[kind]!;
    }
    setState(() => _models = models);
  }

  String _value(ModelKind kind) => _controllers[kind]!.text.trim();

  /// Usages modifiés ; une saisie libre vide ne compte pas (c'est « Réglage du
  /// serveur » qui efface un réglage, pas un champ qu'on n'a pas rempli).
  Map<ModelKind, String> get _changes => {
        for (final kind in ModelKind.values)
          if (_value(kind) != _loaded[kind] && !(_custom[kind]! && _value(kind).isEmpty)) kind: _value(kind),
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

  /// Liste déroulante d'un usage, suivie du champ libre si « Autre… » est choisi.
  Widget _field(ModelKind kind, ServerModels models) {
    final choices = models.available;
    final value = _value(kind);
    final listed = value.isEmpty || choices.any((choice) => choice.id == value);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            key: Key('model-${kind.name}'),
            initialValue: _custom[kind]! || !listed ? _other : value,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: _usages[kind]!.$1,
              helperText: '${_usages[kind]!.$2} · serveur : ${models[kind].fallback}',
              helperMaxLines: 2,
              isDense: true,
            ),
            items: [
              DropdownMenuItem(
                value: '',
                child: Text('Réglage du serveur · ${models[kind].fallback}', overflow: TextOverflow.ellipsis),
              ),
              for (final choice in choices)
                DropdownMenuItem(value: choice.id, child: Text(choice.name, overflow: TextOverflow.ellipsis)),
              const DropdownMenuItem(value: _other, child: Text('Autre…')),
            ],
            onChanged: _saving
                ? null
                : (picked) => setState(() {
                      _custom[kind] = picked == _other;
                      if (picked == _other) {
                        _controllers[kind]!.clear();
                      } else {
                        _controllers[kind]!.text = picked ?? '';
                      }
                    }),
          ),
          if (_custom[kind]!)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextField(
                key: Key('model-${kind.name}-libre'),
                controller: _controllers[kind],
                enabled: !_saving,
                maxLength: 64,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Identifiant du modèle',
                  hintText: 'claude-opus-5-6',
                  helperText: 'Pour un modèle que le serveur ne liste pas encore',
                  counterText: '',
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _save(),
              ),
            ),
        ],
      ),
    );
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
          'Les modèles proposés sont ceux qu’Anthropic liste pour le serveur. Le niveau d’effort, lui, '
          'reste dans son .env.',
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
          for (final kind in ModelKind.values) _field(kind, models),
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
