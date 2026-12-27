import 'package:material_ui/material_ui.dart';

import '../../models/ssh_key.dart';
import '../../theme/theme.dart';

/// What a key is, beside its name wherever keys are listed.
class KeyTypeBadge extends StatelessWidget {
  const KeyTypeBadge(this.sshKey, {super.key});

  final SshKey sshKey;

  @override
  Widget build(BuildContext context) => KeyBadge(label: sshKey.typeLabel);
}

/// The outlined grey label a row in the key list carries, [KeyTypeBadge] for a
/// stored key, its own words for a password or a key not imported yet.
class KeyBadge extends StatelessWidget {
  const KeyBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space8,
        vertical: AppTheme.space2,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceOffset,
        borderRadius: BorderRadius.circular(AppTheme.radiusXs),
        border: Border.all(color: colors.surfaceBorder),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: AppTheme.font11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
