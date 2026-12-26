import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../theme/theme.dart';
import '../ui/app_dialog.dart';
import 'color_swatch_dot.dart';
import 'profile_avatar.dart';

/// The avatar at the top of the machine form: a tap opens [AvatarPicker] in a
/// dialog, so the icons and colours take no room in the form itself.
class AvatarButton extends StatelessWidget {
  const AvatarButton({
    super.key,
    required this.iconName,
    required this.colorHex,
    required this.onIconChanged,
    required this.onColorChanged,
    this.size = 56,
  });

  final String? iconName;
  final String? colorHex;
  final ValueChanged<String> onIconChanged;
  final ValueChanged<String> onColorChanged;
  final double size;

  Future<void> _open(BuildContext context) {
    var icon = iconName;
    var color = colorHex;
    final t = Translations.of(context);
    return showDialog<void>(
      context: context,
      animationStyle: AppTheme.popUpAnimation,
      builder: (ctx) => AppDialog(
        title: t.profileForm.avatar,
        content: StatefulBuilder(
          builder: (context, setDialogState) => AvatarPicker(
            iconName: icon,
            colorHex: color,
            onIconChanged: (id) {
              setDialogState(() => icon = id);
              onIconChanged(id);
            },
            onColorChanged: (hex) {
              setDialogState(() => color = hex);
              onColorChanged(hex);
            },
          ),
        ),
        confirm: AppDialogButton(
          label: t.common.done,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final label = Translations.of(context).profileForm.changeAvatar;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        label: label,
        button: true,
        child: InkResponse(
          onTap: () => _open(context),
          radius: size / 2,
          child: SizedBox.square(
            dimension: size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ProfileAvatar(
                  iconName: iconName,
                  colorHex: colorHex,
                  size: size,
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.surfaceOffset,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.backgroundPrimary,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      PhosphorIconsRegular.pencilSimple,
                      size: AppTheme.icon10,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Preview, icon grid and colour row for a machine's [ProfileAvatar].
///
/// Its own widget rather than a block inside the profile form, so the form
/// reads as the list of fields it is.
class AvatarPicker extends StatelessWidget {
  const AvatarPicker({
    super.key,
    required this.iconName,
    required this.colorHex,
    required this.onIconChanged,
    required this.onColorChanged,
  });

  final String? iconName;
  final String? colorHex;
  final ValueChanged<String> onIconChanged;
  final ValueChanged<String> onColorChanged;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final avatarColor = ProfileAvatarColor.forHex(colorHex);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ProfileAvatar(iconName: iconName, colorHex: colorHex, size: 56),
        const SizedBox(height: AppTheme.space16),
        Wrap(
          spacing: AppTheme.space8,
          runSpacing: AppTheme.space8,
          alignment: WrapAlignment.center,
          children: ProfileAvatarData.icons.map((item) {
            final selected = (iconName ?? 'desktop') == item.id;
            return Tooltip(
              message: t.avatar.icons[item.id]!,
              excludeFromSemantics: true,
              child: Semantics(
                label: t.avatar.icons[item.id]!,
                button: true,
                selected: selected,
                child: GestureDetector(
                  onTap: () => onIconChanged(item.id),
                  child: AnimatedContainer(
                    duration: AppTheme.interactiveDuration,
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: selected
                          ? avatarColor.color.withValues(alpha: 0.15)
                          : context.colors.surfaceOffset,
                      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                      border: selected
                          ? Border.all(
                              color: avatarColor.color.withValues(alpha: 0.5),
                              width: 1.5,
                            )
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: ProfileAvatarGlyph(
                      iconName: item.id,
                      size: 21,
                      color: selected
                          ? avatarColor.color
                          : context.colors.textTertiary,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: AppTheme.space14),
        Wrap(
          spacing: AppTheme.space8,
          runSpacing: AppTheme.space8,
          alignment: WrapAlignment.center,
          children: [
            for (final item in ProfileAvatarColor.colors)
              ColorSwatchDot(
                color: item,
                selected: (colorHex ?? '4DA3FF') == item.hex,
                onTap: () => onColorChanged(item.hex),
              ),
          ],
        ),
      ],
    );
  }
}
