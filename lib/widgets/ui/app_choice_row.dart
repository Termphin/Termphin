import 'package:material_ui/material_ui.dart';

import '../../theme/theme.dart';
import 'selection_action_bar.dart';

/// One of several choices stacked in an `AppCard.fields`: a [label], a line
/// that says what it means, and a round check at the end.
///
/// [selected] is null for a row that answers at once - a list that closes on
/// a tap has nothing to check - and [trailing] can then hold a badge.
///
/// An `InkWell`, not a bare gesture detector, so Tab reaches the row on a
/// desktop and Enter or Space picks it. With no [onTap] the row only shows
/// what was chosen, without a check to press.
class AppChoiceRow extends StatelessWidget {
  const AppChoiceRow({
    super.key,
    required this.label,
    required this.onTap,
    this.hint,
    this.selected,
    this.icon,
    this.leading,
    this.trailing,
    this.menu,
    this.destructive = false,
    this.autofocus = false,
  });

  final String label;
  final String? hint;
  final bool? selected;
  final VoidCallback? onTap;
  final IconData? icon;

  /// Drawn where [icon] goes, in the same column.
  final Widget? leading;
  final Widget? trailing;

  /// The row's own ⋮ button, drawn last. It takes its own taps.
  final Widget? menu;

  /// Drawn in the palette's error colour.
  final bool destructive;

  /// Takes the keyboard focus when it first shows.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hint = this.hint;
    final selected = this.selected;
    final tint = destructive ? colors.error : null;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        autofocus: autofocus,
        child: Semantics(
          inMutuallyExclusiveGroup: selected != null,
          checked: selected,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppTheme.space14,
              hint == null ? AppTheme.space16 : AppTheme.space12,
              menu == null ? AppTheme.space14 : AppTheme.space4,
              hint == null ? AppTheme.space16 : AppTheme.space12,
            ),
            child: Row(
              children: [
                if (icon != null || leading != null) ...[
                  leading ??
                      Icon(
                        icon,
                        size: AppTheme.icon20,
                        color: tint ?? colors.textSecondary,
                      ),
                  const SizedBox(width: AppTheme.space14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: AppTheme.font15,
                          fontWeight: FontWeight.w500,
                          color: tint ?? colors.textPrimary,
                        ),
                      ),
                      if (hint != null) ...[
                        const SizedBox(height: AppTheme.space2),
                        Text(
                          hint,
                          style: colors.uiSmall.copyWith(
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing case final trailing?) ...[
                  const SizedBox(width: AppTheme.space12),
                  trailing,
                ],
                if (selected != null && onTap != null) ...[
                  const SizedBox(width: AppTheme.space12),
                  SelectionCheck(selected: selected, size: AppTheme.icon20),
                ],
                if (menu case final menu?) ...[
                  const SizedBox(width: AppTheme.space4),
                  menu,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
