import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/application/services/participants.service.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/infrastructure/http/auth_interceptor.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';

/// Saisie des personnes présentes ; rafraîchit liste et détail après succès.
Future<void> showParticipantsDialog(BuildContext context, Call call) async {
  final saved = await showDialog<Call>(context: context, builder: (_) => ParticipantsDialog(call: call));
  if (saved == null || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Participants enregistrés')));
}

class ParticipantsDialog extends ConsumerStatefulWidget {
  final Call call;

  const ParticipantsDialog({super.key, required this.call});

  @override
  ConsumerState<ParticipantsDialog> createState() => _ParticipantsDialogState();
}

class _ParticipantsDialogState extends ConsumerState<ParticipantsDialog> {
  late final List<String> _names = [...widget.call.participants];
  TextEditingController? _field;
  FocusNode? _focus;
  bool _saving = false;
  String? _error;

  /// Ajoute les noms tapés (séparés par virgule / point-virgule), sans doublon.
  void _add(String raw) {
    final merged = cleanParticipants([..._names, ...parseParticipants(raw)]);
    setState(() {
      _names
        ..clear()
        ..addAll(merged);
      _field?.clear();
    });
    _focus?.requestFocus();
  }

  Iterable<String> _suggestions(List<String> known, String text) {
    final query = searchKey(text);
    if (query.isEmpty) return const [];
    final taken = _names.map(searchKey).toSet();
    return known.where((n) => !taken.contains(searchKey(n)) && searchKey(n).contains(query)).take(8);
  }

  Future<void> _save() async {
    // Un nom tapé mais pas encore validé compte.
    if (_field?.text.trim().isNotEmpty ?? false) _add(_field!.text);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref.read(callsRepositoryProvider).updateParticipants(widget.call.id, _names);
      ref.invalidate(callDetailProvider(widget.call.id));
      ref.invalidate(callsProvider);
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Échec de l’enregistrement : ${toApiException(e)}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final known = knownParticipants(ref.watch(callsProvider).value ?? const []);
    return AlertDialog(
      title: const Text('Qui était présent ?'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.call.title, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            if (_names.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final name in _names)
                    InputChip(
                      label: Text(name),
                      onDeleted: _saving ? null : () => setState(() => _names.remove(name)),
                      deleteButtonTooltipMessage: 'Retirer $name',
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            Autocomplete<String>(
              optionsBuilder: (value) => _suggestions(known, value.text),
              onSelected: _add,
              fieldViewBuilder: (context, controller, focus, onSubmit) {
                _field = controller;
                _focus = focus;
                return TextField(
                  controller: controller,
                  focusNode: focus,
                  autofocus: true,
                  enabled: !_saving,
                  decoration: InputDecoration(
                    labelText: 'Ajouter une personne',
                    helperText: 'Entrée ou virgule pour ajouter ; suggestions d’après les autres points',
                    errorText: _error,
                    errorMaxLines: 3,
                  ),
                  onChanged: (text) {
                    if (text.contains(RegExp(r'[,;]'))) _add(text);
                  },
                  // Entrée : la suggestion surlignée s'il y en a, sinon le texte tapé ;
                  // champ vide : enregistrer.
                  onSubmitted: (text) {
                    if (text.trim().isEmpty) {
                      _save();
                    } else if (_suggestions(known, text).isNotEmpty) {
                      onSubmit();
                    } else {
                      _add(text);
                    }
                  },
                );
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Enregistrer'),
        ),
      ],
    );
  }
}
