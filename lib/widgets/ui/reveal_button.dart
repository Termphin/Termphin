import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../theme/theme.dart';

/// The eye at the end of a password field. The icon is what a tap does, like
/// its tooltip: an open eye shows a [hidden] password, a crossed one hides it.
class RevealButton extends StatelessWidget {
  const RevealButton({
    super.key,
    required this.hidden,
    required this.onPressed,
  });

  final bool hidden;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    return IconButton(
      tooltip: hidden ? t.common.showPassword : t.common.hidePassword,
      icon: Icon(
        hidden ? PhosphorIconsRegular.eye : PhosphorIconsRegular.eyeSlash,
        size: AppTheme.icon20,
        color: context.colors.textTertiary,
      ),
      onPressed: onPressed,
    );
  }
}
