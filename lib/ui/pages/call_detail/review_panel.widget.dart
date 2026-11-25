import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/diarization.dart';
import 'package:transcriptions/infrastructure/providers/calls_providers.dart';
import 'package:transcriptions/infrastructure/providers/repository_providers.dart';
import 'package:transcriptions/ui/pages/call_detail/call_detail.page.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/utils/format.dart';

/// Validation d'une diarisation avec incohérences bloquantes : l'utilisateur
/// nomme chaque voix (ou confirme), prévisualise, puis envoie vers Dovetail.
class ReviewPanel extends ConsumerStatefulWidget {
  final Call call;
  final DiarizationReport report;

  const ReviewPanel({super.key, required this.call, required this.report});

  @override
  ConsumerState<ReviewPanel> createState() => _ReviewPanelState();
}

class _ReviewPanelState extends ConsumerState<ReviewPanel> {
  late final Map<String, TextEditingController> _names = {
    for (final m in widget.report.mapping) m.speaker: TextEditingController(text: m.name ?? ''),
  };
  bool _applyOverrides = true;
  bool _busy = false;
  DiarizationReport? _preview;
  String? _error;

  @override
  void dispose() {
    for (final c in _names.values) {
      c.dispose();
    }
    super.dispose();
  }

  ReviewDecision _decision(ReviewMode mode) => ReviewDecision(
        mode: mode,
        applyVisualOverrides: _applyOverrides,
        mapping: {
          for (final e in _names.entries) e.key: e.value.text.trim().isEmpty ? null : e.value.text.trim(),
        },
      );

  Future<void> _run(Future<void> Function() body) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await body();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _previewNow() => _run(() async {
        final report = await ref.read(callsRepositoryProvider).previewReview(widget.call.id, _decision(ReviewMode.meet));
        if (mounted) setState(() => _preview = report);
      });

  Future<void> _submit(ReviewMode mode) => _run(() async {
        await ref.read(callsRepositoryProvider).submitReview(widget.call.id, _decision(mode));
        ref.invalidate(callDetailProvider(widget.call.id));
        ref.invalidate(callsProvider);
      });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = Theme.of(context).textTheme;
    final known = widget.report.knownNames;
    final shown = _preview ?? widget.report;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: colors.warning.withValues(alpha: 0.08),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.rule, color: colors.warning),
                    const SizedBox(width: 8),
                    Text('Diarisation à valider', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'L’image et l’audio ne concordent pas assez pour envoyer automatiquement. '
                  'Nommez chaque voix (laisser vide = « Intervenant X »), prévisualisez, puis envoyez vers Dovetail.',
                ),
                const SizedBox(height: 16),
                for (final m in widget.report.mapping)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        CircleAvatar(radius: 16, child: Text(m.speaker)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _names[m.speaker],
                            decoration: InputDecoration(
                              labelText: 'Voix ${m.speaker} · ${formatDuration(m.speakingSeconds)} de parole',
                              helperText: m.votes.isEmpty
                                  ? 'Aucun indice visuel'
                                  : 'Vu à l’image : ${m.votes.entries.map((e) => '${e.key} (${e.value.toStringAsFixed(1)})').join(', ')}',
                              suffixIcon: known.isEmpty
                                  ? null
                                  : PopupMenuButton<String>(
                                      tooltip: 'Noms vus à l’image',
                                      icon: const Icon(Icons.arrow_drop_down),
                                      onSelected: (name) => setState(() => _names[m.speaker]!.text = name),
                                      itemBuilder: (_) => [
                                        for (final n in known) PopupMenuItem(value: n, child: Text(n)),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _applyOverrides,
                  onChanged: (v) => setState(() => _applyOverrides = v),
                  title: const Text('Appliquer les ré-attributions proposées par l’image'),
                  subtitle: const Text('Énoncé par énoncé, quand l’image contredit nettement la voix détectée'),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_error!, style: TextStyle(color: colors.danger)),
                  ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _busy ? null : () => _submit(ReviewMode.meet),
                      icon: const Icon(Icons.send),
                      label: const Text('Valider et envoyer vers Dovetail'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _previewNow,
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text('Prévisualiser'),
                    ),
                    TextButton(
                      onPressed: _busy ? null : () => _submit(ReviewMode.standard),
                      child: const Text('Ignorer la diarisation vidéo (import standard)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        DiarizationSummary(report: shown),
        const SizedBox(height: 12),
        TranscriptCard(key: ValueKey(shown), report: shown),
      ],
    );
  }
}
