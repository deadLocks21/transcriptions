import 'package:intl/intl.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/core/domain/model/diarization.dart';

String formatBytes(int bytes) {
  const units = ['o', 'Ko', 'Mo', 'Go'];
  var value = bytes.toDouble();
  var i = 0;
  while (value >= 1024 && i < units.length - 1) {
    value /= 1024;
    i++;
  }
  return '${value.toStringAsFixed(value >= 100 || i == 0 ? 0 : 1).replaceAll('.', ',')} ${units[i]}';
}

String formatDuration(double? seconds) {
  if (seconds == null) return '—';
  final d = Duration(seconds: seconds.round());
  if (d.inHours > 0) return '${d.inHours} h ${(d.inMinutes % 60).toString().padLeft(2, '0')}';
  if (d.inMinutes > 0) return '${d.inMinutes} min ${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  return '${d.inSeconds} s';
}

/// Horodatage dans l'enregistrement (`12:04` / `1:02:33`).
String formatTimestamp(double seconds) {
  final d = Duration(seconds: seconds.floor());
  final mm = (d.inMinutes % 60).toString().padLeft(2, '0');
  final ss = (d.inSeconds % 60).toString().padLeft(2, '0');
  return d.inHours > 0 ? '${d.inHours}:$mm:$ss' : '$mm:$ss';
}

/// Inverse de [formatTimestamp] : « 12:34 » ou « 1:02:03 » → durée.
Duration parseClock(String clock) =>
    Duration(seconds: clock.split(':').fold(0, (total, part) => total * 60 + (int.tryParse(part) ?? 0)));

String formatDate(DateTime date) => DateFormat("d MMM yyyy 'à' HH:mm", 'fr').format(date);

String statusLabel(CallStatus s) => switch (s) {
      CallStatus.awaitingUpload => 'Envoi incomplet',
      CallStatus.queued => 'En attente',
      CallStatus.processing => 'En traitement',
      CallStatus.needsReview => 'À valider',
      CallStatus.done => 'Terminé',
      CallStatus.failed => 'En échec',
    };

String stepLabel(CallStep s) => switch (s) {
      CallStep.download => 'Récupération depuis Dovetail',
      CallStep.probe => 'Analyse du fichier',
      CallStep.kdrive => 'Archivage kDrive',
      CallStep.transcribe => 'Transcription audio',
      CallStep.visual => 'Lecture des images',
      CallStep.fusion => 'Diarisation audio + vidéo',
      CallStep.dovetail => 'Envoi vers Dovetail',
      CallStep.sidecars => 'Transcription sur kDrive',
    };

String sourceLabel(SourceHint s) => switch (s) {
      SourceHint.auto => 'Auto',
      SourceHint.meet => 'Google Meet',
      SourceHint.other => 'Autre',
    };

String pipelineLabel(Pipeline? p) => switch (p) {
      Pipeline.meet => 'Diarisation vidéo Meet',
      Pipeline.standard => 'Transcription Dovetail',
      Pipeline.import => 'Importé depuis Dovetail',
      null => '—',
    };

String mappingSourceLabel(MappingSource s) => switch (s) {
      MappingSource.visual => 'image',
      MappingSource.review => 'validé',
      MappingSource.none => 'inconnu',
    };

String percent(double x) => '${(x * 100).round()} %';
