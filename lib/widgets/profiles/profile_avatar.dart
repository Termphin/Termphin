import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/theme.dart';
import '../ui/pulsing_dot.dart';

class ProfileAvatarData {
  const ProfileAvatarData(this.id, this.assetName);

  final String id;
  final String assetName;

  String get assetPath => 'assets/icons/profile_avatars/$assetName.svg';

  static const List<ProfileAvatarData> icons = [
    ProfileAvatarData('desktop', 'desktop'),
    ProfileAvatarData('hardDrives', 'hard_drives'),
    ProfileAvatarData('cloud', 'cloud'),
    ProfileAvatarData('database', 'database'),
    ProfileAvatarData('globe', 'globe'),
    ProfileAvatarData('house', 'house'),
    ProfileAvatarData('terminal', 'terminal'),
    ProfileAvatarData('robot', 'robot'),
    ProfileAvatarData('lightning', 'lightning'),
    ProfileAvatarData('shieldCheck', 'shield_check'),
    ProfileAvatarData('gameController', 'game_controller'),
    ProfileAvatarData('cpu', 'cpu'),
  ];

  static String pathForName(String? name) {
    if (name == null) return icons.first.assetPath;
    return icons
        .firstWhere((i) => i.id == name, orElse: () => icons.first)
        .assetPath;
  }
}

class ProfileAvatarGlyph extends StatelessWidget {
  const ProfileAvatarGlyph({
    super.key,
    required this.iconName,
    required this.color,
    required this.size,
  });

  final String? iconName;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      ProfileAvatarData.pathForName(iconName),
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}

class ProfileAvatarColor {
  const ProfileAvatarColor(this.hex, this.color);
  final String hex;
  final Color color;

  Color get background => color.withValues(alpha: 0.15);

  /// The ring and check drawn on a selected swatch. The swatches are a fixed
  /// palette that does not follow the theme, so neither does this.
  static const Color onSwatch = AppTheme.avatarForeground;

  static List<ProfileAvatarColor> colors = [
    ProfileAvatarColor('4DA3FF', AppTheme.avatarPalette[0]),
    ProfileAvatarColor('4ADE80', AppTheme.avatarPalette[1]),
    ProfileAvatarColor('8B5CF6', AppTheme.avatarPalette[2]),
    ProfileAvatarColor('F59E0B', AppTheme.avatarPalette[3]),
    ProfileAvatarColor('F87171', AppTheme.avatarPalette[4]),
    ProfileAvatarColor('06B6D4', AppTheme.avatarPalette[5]),
    ProfileAvatarColor('F472B6', AppTheme.avatarPalette[6]),
  ];

  static ProfileAvatarColor forHex(String? hex) {
    if (hex == null) return colors.first;
    return colors.firstWhere((c) => c.hex == hex, orElse: () => colors.first);
  }
}

/// A machine's icon in its colour, on a plain neutral disc: the colour is
/// carried by the glyph alone, with no tint of the same hue behind it.
///
/// The green ring says this device holds a connection to the machine; the
/// green dot says the machine is online - its agent reports to the presence
/// backend, or this device is connected to it, which proves the same.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.iconName,
    required this.colorHex,
    this.isActive = false,
    this.online = false,
    this.onlineLabel,
    this.checking = false,
    this.checkingLabel,
    this.size = 42,
  });

  final String? iconName;
  final String? colorHex;
  final bool isActive;
  final bool online;

  /// Read out for the dot when [online] puts it there.
  final String? onlineLabel;

  /// Whether the machine is online is still being asked: a grey dot breathes
  /// where the green one goes.
  final bool checking;

  /// Read out for the dot when [checking] puts it there.
  final String? checkingLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final avatarColor = ProfileAvatarColor.forHex(colorHex);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: context.colors.surfaceOffset,
            shape: BoxShape.circle,
            border: isActive
                ? Border.all(color: context.colors.success, width: 1.5)
                : null,
          ),
          alignment: Alignment.center,
          child: ProfileAvatarGlyph(
            iconName: iconName,
            size: size * 0.52,
            color: avatarColor.color,
          ),
        ),
        if (isActive || online)
          _dot(
            context,
            key: online ? const ValueKey('profileOnlineDot') : null,
            label: online ? onlineLabel : null,
            child: _fill(context.colors.success),
          )
        else if (checking)
          _dot(
            context,
            key: const ValueKey('profileCheckingDot'),
            label: checkingLabel,
            child: Pulsing(
              shrinks: false,
              child: _fill(context.colors.textTertiary),
            ),
          ),
      ],
    );
  }

  Widget _fill(Color color) => DecoratedBox(
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: const SizedBox.square(dimension: AppTheme.icon10),
  );

  /// [child] on the avatar's corner, cut out of it by a thin ring in the
  /// colour of the card under it.
  Widget _dot(
    BuildContext context, {
    required Key? key,
    required String? label,
    required Widget child,
  }) => Positioned(
    right: -1.5,
    bottom: -1.5,
    child: Container(
      key: key,
      width: 13,
      height: 13,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.colors.surfaceElevated,
        shape: BoxShape.circle,
      ),
      child: label == null ? child : Semantics(label: label, child: child),
    ),
  );
}
