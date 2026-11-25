import 'package:flutter/material.dart';
import 'package:transcriptions/core/domain/model/call.dart';
import 'package:transcriptions/ui/theme/app_theme.dart';
import 'package:transcriptions/ui/utils/format.dart';

class StatusChip extends StatelessWidget {
  final CallStatus status;

  const StatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final (color, icon) = switch (status) {
      CallStatus.done => (colors.success, Icons.check_circle),
      CallStatus.needsReview => (colors.warning, Icons.rule),
      CallStatus.failed => (colors.danger, Icons.error),
      CallStatus.awaitingUpload => (colors.muted, Icons.cloud_off),
      CallStatus.queued || CallStatus.processing => (colors.info, Icons.autorenew),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(statusLabel(status), style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ),
    );
  }
}
