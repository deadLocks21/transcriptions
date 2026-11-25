import 'package:flutter/material.dart';
import 'package:transcriptions/core/domain/model/diarization.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';

class SeverityIcon extends StatelessWidget {
  final Severity severity;
  final double size;

  const SeverityIcon({super.key, required this.severity, this.size = 20});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return switch (severity) {
      Severity.blocking => Icon(Icons.block, color: colors.danger, size: size),
      Severity.warning => Icon(Icons.warning_amber_rounded, color: colors.warning, size: size),
      Severity.info => Icon(Icons.info_outline, color: colors.info, size: size),
    };
  }
}
