import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/ui/pages/call_detail/player/call_player.controller.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/utils/format.dart';

/// Lecture de l'enregistrement dans le détail : image (vidéo) et commandes.
/// Affiché une fois l'enregistrement archivé (le serveur relaie kDrive).
class CallPlayerCard extends ConsumerStatefulWidget {
  final Call call;

  /// Instant cité par l'assistant : la première lecture y commence.
  final Duration? startAt;

  const CallPlayerCard({super.key, required this.call, this.startAt});

  /// Lecture possible : enregistrement archivé et serveur configuré (pas en démo).
  static bool canShow(WidgetRef ref, Call call) =>
      call.kdriveFolderPath != null && ref.watch(callMediaSourceProvider(call.id)) != null;

  @override
  ConsumerState<CallPlayerCard> createState() => _CallPlayerCardState();
}

class _CallPlayerCardState extends ConsumerState<CallPlayerCard> {
  /// Position pendant qu'on fait glisser le curseur (la lecture n'avance qu'au relâchement).
  double? _dragging;

  @override
  void initState() {
    super.initState();
    final startAt = widget.startAt;
    if (startAt == null) return;
    // Différé : un provider ne se modifie pas pendant la construction.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(callPlayerProvider(widget.call.id).notifier).cue(startAt);
    });
  }

  static const _rates = [1.0, 1.25, 1.5, 1.75, 2.0];

  String _rateLabel(double r) => '${r.toString().replaceAll(RegExp(r'\.0$'), '').replaceAll('.', ',')}×';

  @override
  Widget build(BuildContext context) {
    final id = widget.call.id;
    final state = ref.watch(callPlayerProvider(id));
    final player = ref.read(callPlayerProvider(id).notifier);
    final colors = context.appColors;
    final video = widget.call.mediaKind == MediaKind.video;
    final total = state.duration > Duration.zero
        ? state.duration
        : Duration(milliseconds: ((widget.call.durationSeconds ?? 0) * 1000).round());
    final maxMs = total.inMilliseconds.toDouble();
    final valueMs = (_dragging ?? state.position.inMilliseconds.toDouble()).clamp(0.0, maxMs > 0 ? maxMs : 0.0);

    void skip(int seconds) {
      final target = state.position + Duration(seconds: seconds);
      player.seek(target < Duration.zero ? Duration.zero : (total > Duration.zero && target > total ? total : target));
    }

    final timeStyle = TextStyle(color: colors.muted, fontFeatures: const [FontFeature.tabularFigures()]);
    final buttons = [
      IconButton(
        tooltip: 'Reculer de 10 s',
        onPressed: state.opened ? () => skip(-10) : null,
        icon: const Icon(Icons.replay_10),
      ),
      IconButton.filledTonal(
        tooltip: state.playing ? 'Pause' : 'Lire',
        onPressed: player.toggle,
        icon: state.buffering && state.playing
            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(state.playing ? Icons.pause : Icons.play_arrow),
      ),
      IconButton(
        tooltip: 'Avancer de 10 s',
        onPressed: state.opened ? () => skip(10) : null,
        icon: const Icon(Icons.forward_10),
      ),
    ];
    final seekBar = [
      Text(formatTimestamp(valueMs / 1000), style: timeStyle),
      Expanded(
        child: Slider(
          value: valueMs,
          max: maxMs > 0 ? maxMs : 1,
          onChanged: maxMs > 0 ? (v) => setState(() => _dragging = v) : null,
          onChangeEnd: (v) {
            setState(() => _dragging = null);
            player.seek(Duration(milliseconds: v.round()));
          },
        ),
      ),
      Text(formatTimestamp(total.inMilliseconds / 1000), style: timeStyle),
    ];
    final rate = PopupMenuButton<double>(
      tooltip: 'Vitesse de lecture',
      initialValue: state.rate,
      onSelected: player.setRate,
      itemBuilder: (_) => [for (final r in _rates) PopupMenuItem(value: r, child: Text(_rateLabel(r)))],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Text(_rateLabel(state.rate), style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
    // Mobile : la barre de progression sur sa propre ligne.
    final controls = isCompactWidth(context)
        ? Column(
            children: [
              Row(children: seekBar),
              Row(
                children: [
                  const Spacer(),
                  ...buttons,
                  Expanded(
                    child: Align(alignment: Alignment.centerRight, child: rate),
                  ),
                ],
              ),
            ],
          )
        : Row(children: [...buttons, const SizedBox(width: 4), ...seekBar, rate]);

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.space): player.toggle},
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (video)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: ColoredBox(
                  color: Colors.black,
                  child: GestureDetector(
                    onTap: player.toggle,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ?state.surface,
                        if (!state.opened)
                          const Center(child: Icon(Icons.play_circle_outline, size: 64, color: Colors.white70)),
                      ],
                    ),
                  ),
                ),
              ),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: controls),
            if (!state.opened && state.resumeAt != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
                child: Row(
                  children: [
                    Icon(Icons.history, size: 18, color: colors.muted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Reprise à ${formatTimestamp(state.resumeAt!.inMilliseconds / 1000)}',
                        style: TextStyle(color: colors.muted),
                      ),
                    ),
                    TextButton(onPressed: player.restart, child: const Text('Depuis le début')),
                  ],
                ),
              ),
            if (state.error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text('Lecture impossible : ${state.error}', style: TextStyle(color: colors.danger)),
              ),
          ],
        ),
      ),
    );
  }
}
