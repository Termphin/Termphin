import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../theme/theme.dart';
import 'profile_avatar.dart';

/// One colour to pick for a machine or a group: a filled disc, ringed and
/// checked while it is the picked one, that a screen reader knows by the
/// colour's name.
class ColorSwatchDot extends StatelessWidget {
  const ColorSwatchDot({
    super.key,
    required ProfileAvatarColor this.color,
    required this.selected,
    required this.onTap,
  });

  /// "No color": filled like a field, so its mark takes the text colour.
  const ColorSwatchDot.none({
    super.key,
    required this.selected,
    required this.onTap,
  }) : color = null;

  final ProfileAvatarColor? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final color = this.color;
    final mark = color == null
        ? colors.textPrimary
        : ProfileAvatarColor.onSwatch;
    final name = color == null ? t.groups.noColor : t.avatar.colors[color.hex]!;
    return Tooltip(
      message: name,
      excludeFromSemantics: true,
      child: Semantics(
        label: name,
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: AppTheme.interactiveDuration,
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color?.color ?? colors.fieldFill,
              shape: BoxShape.circle,
              border: selected
                  ? Border.all(color: mark, width: 2.5)
                  : color == null
                  ? Border.all(color: colors.surfaceBorderStrong)
                  : null,
            ),
            child: selected
                ? Icon(
                    PhosphorIconsRegular.check,
                    size: AppTheme.icon16,
                    color: mark,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
