import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../services/app/app_commands.dart';
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import '../ui/key_caps.dart';

/// Kept clear between the chip and the screen's edges and the cursor row.
const _kMargin = 8.0;
const _kGap = 4.0;

/// Height the chip is assumed to take when deciding whether it fits above.
const _kHeight = 40.0;

/// Offers to type a saved password, shown over the terminal where a program
/// waits for one (`isPasswordPrompt`).
///
/// Over the terminal rather than in the toolbar, next to the prompt it
/// answers, so it reads as an answer to that prompt and goes with it. It
/// never types anything on its own: a server can print `Password:` as
/// easily as `sudo` can, so the tap is what says this prompt is real.
class PasswordPromptChip extends StatelessWidget {
  const PasswordPromptChip({
    super.key,
    required this.cursor,
    required this.onFill,
    required this.onDismiss,
  });

  /// The cursor's cell, in the enclosing Stack.
  final Rect cursor;

  final VoidCallback onFill;

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final shortcut = isDesktopPlatform
        ? AppCommands.shortcutLabel(AppCommand.typePassword)
        : null;
    return Positioned.fill(
      child: CustomSingleChildLayout(
        delegate: _ChipLayout(cursor),
        child: Material(
          key: const ValueKey('passwordPromptChip'),
          color: colors.surfaceCard,
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            side: BorderSide(color: colors.surfaceBorderStrong),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: onFill,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.space12,
                    AppTheme.space8,
                    AppTheme.space8,
                    AppTheme.space8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        PhosphorIconsRegular.key,
                        size: AppTheme.icon16,
                        color: colors.primary,
                      ),
                      const SizedBox(width: AppTheme.space8),
                      Text(
                        t.terminal.passwordFill,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: AppTheme.font14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (shortcut != null) ...[
                        const SizedBox(width: AppTheme.space8),
                        KeyCaps([shortcut]),
                      ],
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: t.terminal.passwordDismiss,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  PhosphorIconsRegular.x,
                  size: AppTheme.icon16,
                  color: colors.textTertiary,
                ),
                onPressed: onDismiss,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Puts the chip under the prompt's row, or over it when the row is at the
/// bottom, starting at the cursor and moving left only as far as it must.
class _ChipLayout extends SingleChildLayoutDelegate {
  const _ChipLayout(this.cursor);

  final Rect cursor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.max(0, constraints.maxWidth - 2 * _kMargin),
      );

  @override
  Offset getPositionForChild(Size size, Size child) {
    final maxLeft = math.max(_kMargin, size.width - child.width - _kMargin);
    final left = cursor.left.clamp(_kMargin, maxLeft);
    final below = size.height - cursor.bottom - _kGap - _kMargin >= _kHeight;
    final top = below
        ? cursor.bottom + _kGap
        : math.max(_kMargin, cursor.top - _kGap - child.height);
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(_ChipLayout old) => old.cursor != cursor;
}
