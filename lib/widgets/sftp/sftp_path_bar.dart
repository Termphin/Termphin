import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../services/app/app_commands.dart';
import '../../services/sftp/remote_path.dart';
import '../../services/sftp/sftp_remote_ops.dart';
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import '../../utils/sftp_path.dart';
import '../ui/app_dropdown.dart';
import '../ui/clipboard_and_links.dart';
import '../ui/context_bar.dart';
import 'sftp_shortcuts.dart';

/// How tall the path bar is on a desktop, where a pointer needs no 48pt
/// target and the listing below deserves the room.
const double kCompactSftpPathBarHeight = 36;

/// The breadcrumb row above the listing: a quick-locations menu on the left,
/// the current folder's path segments, and the refresh, sort and hidden-files
/// controls. Tapping the path turns it into a text field so a path can be
/// typed or pasted in directly.
class SftpPathBar extends StatefulWidget {
  const SftpPathBar({
    super.key,
    required this.currentPath,
    required this.refreshing,
    required this.showHidden,
    required this.locations,
    required this.onNavigateToSegment,
    required this.onNavigateToPath,
    this.onLocationsMenuOpened,
    required this.onPathSubmitted,
    required this.onRefresh,
    this.onSort,
    required this.onToggleHidden,
    required this.onEditingChanged,
    this.trailing,
  });

  final String currentPath;
  final bool refreshing;
  final bool showHidden;
  final List<SftpQuickLocation> locations;
  final ValueChanged<int> onNavigateToSegment;
  final ValueChanged<String> onNavigateToPath;
  final VoidCallback? onLocationsMenuOpened;

  /// The trimmed text the user typed or pasted, still in display form.
  final ValueChanged<String> onPathSubmitted;
  final VoidCallback onRefresh;

  /// Null where the listing sorts itself - a desktop's is a table whose
  /// header does it, and a button for the same would be a second way in.
  final VoidCallback? onSort;
  final VoidCallback onToggleHidden;
  final ValueChanged<bool> onEditingChanged;

  /// The "+" menu, kept here rather than floating over the list - down there
  /// it covered the last row and the overflow button on it, since the list
  /// has no bottom padding.
  final Widget? trailing;

  @override
  State<SftpPathBar> createState() => _SftpPathBarState();
}

class _SftpPathBarState extends State<SftpPathBar> {
  bool _editingPath = false;
  late final TextEditingController _pathController;
  late final FocusNode _pathFocusNode;

  @override
  void initState() {
    super.initState();
    _pathController = TextEditingController();
    _pathFocusNode = FocusNode();
    _pathFocusNode.addListener(() {
      if (!_pathFocusNode.hasFocus && _editingPath) {
        setState(() => _editingPath = false);
        _pathController.text = widget.currentPath;
        widget.onEditingChanged(false);
      }
    });
  }

  @override
  void didUpdateWidget(covariant SftpPathBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentPath != oldWidget.currentPath) {
      _pathController.text = widget.currentPath;
    }
  }

  @override
  void dispose() {
    _pathController.dispose();
    _pathFocusNode.dispose();
    super.dispose();
  }

  /// Pull to refresh also works over the list below, though nothing on
  /// screen says so. [trailing] comes last, so the one action that writes
  /// to the server sits apart from the two that only change what is on
  /// screen.
  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final accent = colors.primary;
    final textPrimary = colors.textPrimary;
    final textSecondary = colors.textSecondary;
    final textTertiary = textPrimary.withValues(alpha: 0.58);
    final isWindowsPath = isWindowsSftpPath(widget.currentPath);
    final segments = remotePathSegments(widget.currentPath);
    final compact = isDesktopPlatform;
    final pathFont = compact ? AppTheme.font13 : AppTheme.font14;

    final folderTrigger = SizedBox(
      height: compact ? AppTheme.space32 : AppTheme.space40,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.space6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              PhosphorIconsFill.folderOpen,
              color: accent,
              size: compact ? AppTheme.icon16 : AppTheme.icon20,
            ),
            const SizedBox(width: AppTheme.space2),
            Icon(
              PhosphorIconsRegular.caretDown,
              color: accent,
              size: AppTheme.icon12,
            ),
          ],
        ),
      ),
    );

    Widget tool({
      required IconData icon,
      required Color color,
      required VoidCallback? onTap,
      String? tooltip,
    }) {
      final button = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: compact ? AppTheme.space32 : AppTheme.space40,
          child: Icon(
            icon,
            color: color,
            size: compact ? AppTheme.icon16 : AppTheme.icon20,
          ),
        ),
      );
      return tooltip == null
          ? button
          : Tooltip(message: tooltip, child: button);
    }

    return Container(
      height: compact ? kCompactSftpPathBarHeight : ContextBar.height,
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        border: Border(bottom: BorderSide(color: colors.surfaceBorder)),
      ),
      padding: const EdgeInsets.only(
        left: AppTheme.space4,
        right: AppTheme.space4,
      ),
      child: Row(
        children: [
          AppActionDropdown<String>(
            width: 240,
            direction: DropdownDirection.right,
            tooltip: t.sftp.locations,
            onSelected: widget.onNavigateToPath,
            onMenuStateChange: (open) {
              if (open) widget.onLocationsMenuOpened?.call();
            },
            items: [
              for (final loc in widget.locations)
                DropdownItem<String>(
                  value: loc.path,
                  intrinsicHeight: true,
                  child: AppDropdownItem(
                    icon: switch (loc.kind) {
                      SftpQuickLocationKind.home => PhosphorIconsRegular.house,
                      SftpQuickLocationKind.drive =>
                        PhosphorIconsRegular.hardDrives,
                      SftpQuickLocationKind.folder =>
                        PhosphorIconsRegular.folder,
                    },
                    label: loc.kind == SftpQuickLocationKind.home
                        ? t.sftp.homeFolder
                        : sftpPathToDisplay(loc.path),
                    selected: sameSftpPath(loc.path, widget.currentPath),
                  ),
                ),
            ],
            child: folderTrigger,
          ),
          const SizedBox(width: AppTheme.space2),
          Expanded(
            child: _editingPath
                ? TextField(
                    controller: _pathController,
                    focusNode: _pathFocusNode,
                    autofocus: true,
                    onTapOutside: (_) => _pathFocusNode.unfocus(),
                    style: colors.monoStyle.copyWith(
                      color: textPrimary,
                      fontSize: pathFont,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                    ),
                    onSubmitted: (value) {
                      setState(() => _editingPath = false);
                      widget.onEditingChanged(false);
                      widget.onPathSubmitted(value.trim());
                    },
                  )
                : GestureDetector(
                    onTap: () {
                      _pathController.text = sftpPathToDisplay(
                        widget.currentPath,
                      );
                      setState(() => _editingPath = true);
                      widget.onEditingChanged(true);
                      Future.delayed(
                        Duration.zero,
                        () => _pathFocusNode.requestFocus(),
                      );
                    },
                    onLongPress: () => copyToClipboard(
                      context,
                      sftpPathToDisplay(widget.currentPath),
                      message: t.sftp.pathCopied,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        reverse: true,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: constraints.maxWidth,
                          ),
                          child: Row(
                            children: [
                              for (var i = 0; i < segments.length; i++) ...[
                                if (i > 0)
                                  Text(
                                    isWindowsPath ? r' \ ' : ' / ',
                                    style: colors.monoStyle.copyWith(
                                      color: textTertiary,
                                      fontSize: pathFont,
                                    ),
                                  ),
                                GestureDetector(
                                  onTap: () => widget.onNavigateToSegment(i),
                                  child: Text(
                                    segments[i],
                                    style: colors.monoStyle.copyWith(
                                      color: i == segments.length - 1
                                          ? textPrimary
                                          : textSecondary,
                                      fontSize: pathFont,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: AppTheme.space4),
          tool(
            icon: PhosphorIconsFill.arrowClockwise,
            color: textTertiary,
            tooltip: AppCommands.tooltipFor(
              t.common.refresh,
              SftpShortcuts.refresh,
            ),
            onTap: widget.refreshing ? null : widget.onRefresh,
          ),
          if (widget.onSort != null)
            tool(
              icon: PhosphorIconsFill.sortAscending,
              color: textTertiary,
              onTap: widget.onSort,
            ),
          tool(
            icon: widget.showHidden
                ? PhosphorIconsFill.eye
                : PhosphorIconsFill.eyeSlash,
            color: widget.showHidden ? accent : textTertiary,
            tooltip: AppCommands.tooltipFor(
              t.sftp.showHidden,
              SftpShortcuts.toggleHidden,
            ),
            onTap: widget.onToggleHidden,
          ),
          if (widget.trailing != null) widget.trailing!,
        ],
      ),
    );
  }
}
