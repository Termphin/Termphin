import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../theme/theme.dart';

enum OutcomeTone { success, warning, error }

/// How something the user just started turned out, shown under its button. A
/// live region, so a screen reader reads it out when it appears.
class OutcomeLine extends StatelessWidget {
  const OutcomeLine(this.text, {super.key, required this.tone});

  final String text;
  final OutcomeTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (icon, color) = switch (tone) {
      OutcomeTone.success => (PhosphorIconsRegular.checkCircle, colors.success),
      OutcomeTone.warning => (PhosphorIconsRegular.warning, colors.warning),
      OutcomeTone.error => (PhosphorIconsRegular.warningCircle, colors.error),
    };
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppTheme.icon18, color: color),
          const SizedBox(width: AppTheme.space8),
          Expanded(
            child: Text(text, style: colors.uiSmall.copyWith(color: color)),
          ),
        ],
      ),
    );
  }
}
