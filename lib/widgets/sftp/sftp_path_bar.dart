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

/// What the path bar's `⋮` offers about the folder on screen.
enum SftpFolderAction {
  refresh,
  sort,
  showHidden,
  favorite,
  openTerminal,
  diskUsage,
  details,
}

/// The breadcrumb row above the listing: the places menu on the left, the
/// current folder's path segments, then search, [trailing] and the rest in a
/// menu. Tapping the path turns it into a text field so a path can be typed
/// or pasted in directly.
///
/// On a phone only what is used all the time has a button of its own: five of
/// them left the path itself no room. A desktop has the width, and keeps
/// refresh and hidden files in the open.
class SftpPathBar extends StatefulWidget {
  const SftpPathBar({
    super.key,
    required this.currentPath,
    required this.refreshing,
    required this.showHidden,
    required this.locations,
    this.favorites = const [],
    this.recent = const [],
    this.home,
    required this.onNavigateToSegment,
    required this.onNavigateToPath,
    this.onLocationsMenuOpened,
    required this.onPathSubmitted,
    required this.onSearch,
    required this.onAction,
    this.terminalAvailable = false,
    required this.onEditingChanged,
    this.trailing,
  });

  final String currentPath;
  final bool refreshing;
  final bool showHidden;
  final List<SftpQuickLocation> locations;

  /// Starred folders, and the last ones worked in, as SFTP paths. Both come
  /// before [locations], which are the same on every server.
  final List<String> favorites;
  final List<String> recent;

  /// Written `~` in the places menu.
  final String? home;
  final ValueChanged<int> onNavigateToSegment;
  final ValueChanged<String> onNavigateToPath;
  final VoidCallback? onLocationsMenuOpened;

  /// The trimmed text the user typed or pasted, still in display form.
  final ValueChanged<String> onPathSubmitted;
  final VoidCallback onSearch;
  final ValueChanged<SftpFolderAction> onAction;

  /// Whether a terminal can be opened in the folder on screen.
  final bool terminalAvailable;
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

  /// The places menu: what the user starred, where they worked last, then
  /// what every server has. A folder in two of those shows once.
  List<({String path, String label, IconData icon})> _places(Translations t) {
    final places = <({String path, String label, IconData icon})>[];
    void add(String path, String label, IconData icon) {
      if (places.any((place) => sameSftpPath(place.path, path))) return;
      places.add((path: path, label: label, icon: icon));
    }

    for (final location in widget.locations) {
      if (location.kind == SftpQuickLocationKind.home) {
        add(location.path, t.sftp.homeFolder, PhosphorIconsRegular.house);
      }
    }
    for (final path in widget.favorites) {
      add(path, _shortPath(path), PhosphorIconsFill.star);
    }
    for (final path in widget.recent) {
      add(path, _shortPath(path), PhosphorIconsRegular.clockCounterClockwise);
    }
    for (final location in widget.locations) {
      add(
        location.path,
        sftpPathToDisplay(location.path),
        location.kind == SftpQuickLocationKind.drive
            ? PhosphorIconsRegular.hardDrives
            : PhosphorIconsRegular.folder,
      );
    }
    return places;
  }

  String _shortPath(String path) {
    final home = widget.home;
    if (home == null || home == '/' || isWindowsSftpPath(path)) {
      return sftpPathToDisplay(path);
    }
    return path.startsWith('$home/')
        ? '~${path.substring(home.length)}'
        : sftpPathToDisplay(path);
  }

  DropdownItem<SftpFolderAction> _action(
    SftpFolderAction action,
    IconData icon,
    String label, {
    bool selected = false,
  }) => DropdownItem(
    value: action,
    intrinsicHeight: true,
    child: AppDropdownItem(icon: icon, label: label, selected: selected),
  );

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
    final starred = widget.favorites.any(
      (path) => sameSftpPath(path, widget.currentPath),
    );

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
            width: 264,
            direction: DropdownDirection.right,
            tooltip: t.sftp.locations,
            onSelected: widget.onNavigateToPath,
            onMenuStateChange: (open) {
              if (open) widget.onLocationsMenuOpened?.call();
            },
            items: [
              for (final place in _places(t))
                DropdownItem<String>(
                  value: place.path,
                  intrinsicHeight: true,
                  child: AppDropdownItem(
                    icon: place.icon,
                    label: place.label,
                    selected: sameSftpPath(place.path, widget.currentPath),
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
          if (compact) ...[
            tool(
              icon: PhosphorIconsRegular.arrowClockwise,
              color: textTertiary,
              tooltip: AppCommands.tooltipFor(
                t.common.refresh,
                SftpShortcuts.refresh,
              ),
              onTap: widget.refreshing
                  ? null
                  : () => widget.onAction(SftpFolderAction.refresh),
            ),
            tool(
              icon: widget.showHidden
                  ? PhosphorIconsRegular.eye
                  : PhosphorIconsRegular.eyeSlash,
              color: widget.showHidden ? accent : textTertiary,
              tooltip: AppCommands.tooltipFor(
                t.sftp.showHidden,
                SftpShortcuts.toggleHidden,
              ),
              onTap: () => widget.onAction(SftpFolderAction.showHidden),
            ),
          ],
          tool(
            icon: PhosphorIconsRegular.magnifyingGlass,
            color: textTertiary,
            tooltip: AppCommands.tooltipFor(
              t.sftp.search,
              SftpShortcuts.search,
            ),
            onTap: widget.onSearch,
          ),
          if (widget.trailing != null) widget.trailing!,
          AppActionDropdown<SftpFolderAction>(
            width: 240,
            tooltip: t.sftp.moreActions,
            iconSize: compact ? AppTheme.icon18 : AppTheme.icon22,
            buttonSize: compact ? AppTheme.space32 : AppTheme.space40,
            iconColor: textTertiary,
            onSelected: widget.onAction,
            items: [
              if (!compact) ...[
                _action(
                  SftpFolderAction.refresh,
                  PhosphorIconsRegular.arrowClockwise,
                  t.common.refresh,
                ),
                _action(
                  SftpFolderAction.sort,
                  PhosphorIconsRegular.sortAscending,
                  t.sftp.sortBy,
                ),
                _action(
                  SftpFolderAction.showHidden,
                  PhosphorIconsRegular.eye,
                  t.sftp.showHidden,
                  selected: widget.showHidden,
                ),
              ],
              if (starred)
                _action(
                  SftpFolderAction.favorite,
                  PhosphorIconsFill.star,
                  t.sftp.removeFavorite,
                )
              else
                _action(
                  SftpFolderAction.favorite,
                  PhosphorIconsRegular.star,
                  t.sftp.addFavorite,
                ),
              if (widget.terminalAvailable)
                _action(
                  SftpFolderAction.openTerminal,
                  PhosphorIconsRegular.terminalWindow,
                  t.sftp.openTerminalHere,
                ),
              _action(
                SftpFolderAction.diskUsage,
                PhosphorIconsRegular.chartPieSlice,
                t.usage.title,
              ),
              _action(
                SftpFolderAction.details,
                PhosphorIconsRegular.info,
                t.sftp.details,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
