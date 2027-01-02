import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import '../ui/bar_icon_button.dart';
import '../ui/context_bar.dart';
import 'sftp_path_bar.dart';

/// Takes the place of the path bar while the listing is being searched. What
/// is typed narrows the folder down at once; the keyboard's own search key
/// looks in the folders below it too.
class SftpSearchBar extends StatelessWidget {
  const SftpSearchBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
    required this.onLeave,
    required this.onClose,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;

  /// Down, from the field into the rows.
  final VoidCallback onLeave;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final compact = isDesktopPlatform;
    return Container(
      height: compact ? kCompactSftpPathBarHeight : ContextBar.height,
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        border: Border(bottom: BorderSide(color: colors.surfaceBorder)),
      ),
      padding: const EdgeInsets.only(
        left: AppTheme.space16,
        right: AppTheme.space10,
      ),
      child: Row(
        children: [
          Icon(
            PhosphorIconsRegular.magnifyingGlass,
            size: compact ? AppTheme.icon16 : AppTheme.icon20,
            color: colors.textTertiary,
          ),
          const SizedBox(width: AppTheme.space10),
          Expanded(
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.escape): onClose,
                const SingleActivator(LogicalKeyboardKey.arrowDown): onLeave,
              },
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                autofocus: true,
                autocorrect: false,
                textInputAction: TextInputAction.search,
                onChanged: onChanged,
                onSubmitted: (_) => onSubmitted(),
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: compact ? AppTheme.font13 : AppTheme.font14,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  hintText: t.sftp.searchHint,
                ),
              ),
            ),
          ),
          BarIconButton(
            icon: PhosphorIconsRegular.x,
            size: compact ? AppTheme.icon16 : AppTheme.icon18,
            tooltip: t.sftp.closeSearch,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// The line under the search bar: the offer to look in the folders below,
/// that it is being done, or what it came to.
class SftpSearchStatus extends StatelessWidget {
  const SftpSearchStatus({
    super.key,
    required this.label,
    this.busy = false,
    this.onTap,
    this.onCancel,
  });

  final String label;
  final bool busy;
  final VoidCallback? onTap;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final active = onTap != null;
    return Material(
      color: colors.primary.invisible,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(
            minHeight: isDesktopPlatform ? AppTheme.space32 : 44,
          ),
          padding: const EdgeInsets.only(
            left: AppTheme.space16,
            right: AppTheme.space10,
          ),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.surfaceDivider)),
          ),
          child: Row(
            children: [
              if (busy)
                const SizedBox.square(
                  dimension: AppTheme.icon16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(
                  active
                      ? PhosphorIconsRegular.treeStructure
                      : PhosphorIconsRegular.listMagnifyingGlass,
                  size: AppTheme.icon18,
                  color: active ? colors.primary : colors.textTertiary,
                ),
              const SizedBox(width: AppTheme.space12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: active ? colors.primary : colors.textSecondary,
                    fontSize: AppTheme.font13,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              if (onCancel != null)
                TextButton(
                  onPressed: onCancel,
                  child: Text(Translations.of(context).common.cancel),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
