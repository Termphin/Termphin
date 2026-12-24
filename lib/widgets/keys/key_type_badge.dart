import 'package:material_ui/material_ui.dart';

import '../../models/ssh_key.dart';
import '../../theme/theme.dart';

/// What a key is, beside its name wherever keys are listed.
class KeyTypeBadge extends StatelessWidget {
  const KeyTypeBadge(this.type, {super.key});

  final SshKeyType type;

  @override
  Widget build(BuildContext context) => KeyBadge(
    label: type.label,
    color: switch (type) {
      SshKeyType.ed25519 => context.colors.success,
      SshKeyType.rsa2048 || SshKeyType.rsa4096 => context.colors.primary,
    },
  );
}

/// The outlined label a row in the key list carries, [KeyTypeBadge] for a
/// stored key, its own words for a password or a key not imported yet.
class KeyBadge extends StatelessWidget {
  const KeyBadge({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space8,
        vertical: AppTheme.space2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppTheme.radiusXs),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: AppTheme.font11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
