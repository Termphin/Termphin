import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../services/app/app_commands.dart';
import '../../services/settings/setting.dart';
import '../../services/settings/sidebar_settings.dart';
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import '../terminal/notice_dot.dart';
import '../ui/app_badge.dart';

/// Width of a wide-layout side rail with its labels showing.
const double kNavRailWidth = 240;

/// Width of the same rail collapsed to icons only - one icon plus the
/// padding either side of it, and nothing else. Wide enough that a 20pt icon
/// still sits in a 48pt tap target rather than against the edges.
const double kNavRailCollapsedWidth = 64;

/// The width while the edge is being dragged, null otherwise. The setting is
/// written once, when the drag ends, rather than on every pointer move.
final ValueNotifier<double?> _draggedWidth = ValueNotifier(null);

/// A desktop's rail is as wide as the user dragged it; a tablet's is fixed.
double navRailWidth(bool collapsed) {
  if (collapsed) return kNavRailCollapsedWidth;
  if (!isDesktopPlatform) return kNavRailWidth;
  return _draggedWidth.value ?? sidebarWidthSetting.value;
}

/// How long a rail takes to reach a new width: nothing while it follows the
/// pointer, where an animation would trail behind the hand.
Duration get navRailMotion =>
    _draggedWidth.value == null ? AppTheme.motionSlow : Duration.zero;

/// What the terminal's rail collapses on: its own setting on a
/// [isBookLayout], the one it shares with `MainShell`'s rail elsewhere.
Setting<bool> terminalRailSetting(BuildContext context) => isBookLayout(context)
    ? bookTerminalRailCollapsedSetting
    : sidebarCollapsedSetting;

/// Rebuilds a rail when it collapses or is resized, and on a desktop puts the
/// edge that resizes it down its right side.
///
/// Both rails are built through this, so the handle and the width are one
/// thing to both, as [collapsedSetting] mostly is. Collapsed there is
/// no edge to drag: the hamburger is the way back.
class SidebarBuilder extends StatelessWidget {
  SidebarBuilder({
    super.key,
    required this.builder,
    Setting<bool>? collapsedSetting,
  }) : collapsedSetting = collapsedSetting ?? sidebarCollapsedSetting;

  final Widget Function(BuildContext context, bool collapsed) builder;

  /// What says whether this rail is collapsed.
  final Setting<bool> collapsedSetting;

  static final Listenable _changes = Listenable.merge([
    sidebarCollapsedSetting,
    bookTerminalRailCollapsedSetting,
    sidebarWidthSetting,
    _draggedWidth,
  ]);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _changes,
      builder: (context, _) {
        final collapsed = collapsedSetting.value;
        final rail = builder(context, collapsed);
        if (!isDesktopPlatform || collapsed) return rail;
        return Stack(
          children: [
            rail,
            const Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: _SidebarResizeEdge.hitWidth,
              child: _SidebarResizeEdge(),
            ),
          ],
        );
      },
    );
  }
}

/// The strip along a desktop rail's right edge that drags it wider or
/// narrower. A double click puts the default width back.
class _SidebarResizeEdge extends StatefulWidget {
  const _SidebarResizeEdge();

  static const double hitWidth = 6;

  @override
  State<_SidebarResizeEdge> createState() => _SidebarResizeEdgeState();
}

class _SidebarResizeEdgeState extends State<_SidebarResizeEdge> {
  bool _hovered = false;

  void _drag(DragUpdateDetails details) {
    final from = _draggedWidth.value ?? sidebarWidthSetting.value;
    _draggedWidth.value = (from + details.delta.dx)
        .clamp(kSidebarMinWidth, kSidebarMaxWidth)
        .toDouble();
  }

  void _settle() {
    final width = _draggedWidth.value;
    _draggedWidth.value = null;
    if (width != null) unawaited(sidebarWidthSetting.set(width));
  }

  @override
  Widget build(BuildContext context) {
    final active = _hovered || _draggedWidth.value != null;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: _drag,
        onHorizontalDragEnd: (_) => _settle(),
        onHorizontalDragCancel: _settle,
        onDoubleTap: () =>
            unawaited(sidebarWidthSetting.set(sidebarWidthSetting.fallback)),
        child: Align(
          alignment: Alignment.centerRight,
          child: AnimatedContainer(
            duration: AppTheme.motionFast,
            width: 2,
            color: active
                ? context.colors.primary
                : context.colors.primary.invisible,
          ),
        ),
      ),
    );
  }
}

/// The hamburger that collapses either rail, by way of the rail's own
/// [collapsedSetting].
///
/// Both rails draw it themselves rather than sharing a header widget: the nav
/// rail has nothing else along the top, and the terminal's rail has to stand
/// it next to the back button it already had.
class NavRailToggleButton extends StatelessWidget {
  NavRailToggleButton({
    super.key,
    required this.collapsed,
    Setting<bool>? collapsedSetting,
  }) : collapsedSetting = collapsedSetting ?? sidebarCollapsedSetting;

  final bool collapsed;
  final Setting<bool> collapsedSetting;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
    );
    return Tooltip(
      message: AppCommands.tooltip(
        collapsed ? t.nav.expandSidebar : t.nav.collapseSidebar,
        AppCommand.toggleSidebar,
      ),
      child: Material(
        color: context.colors.backgroundPrimary.invisible,
        shape: shape,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            unawaited(collapsedSetting.set(!collapsed));
          },
          customBorder: shape,
          child: SizedBox.square(
            dimension: 40,
            child: Icon(
              PhosphorIconsRegular.list,
              size: AppTheme.icon20,
              color: context.colors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// One destination of the app's own navigation - Machines, Snippets, Keys,
/// Settings - as both rails draw it.
class ShellNavItem {
  const ShellNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.count = 0,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// How many things of this destination are running. A rail shows it beside
  /// the label, a phone's bar has the dock above it for that.
  final int count;
}

/// A destination's row in a side rail. Shared by `MainShell`'s sidebar and the
/// terminal's: on a desktop they are the same strip with the same rows at the
/// top, so the terminal is a place in the navigation rather than a screen
/// over it that has to be backed out of.
class SidebarNavItem extends StatelessWidget {
  const SidebarNavItem({
    super.key,
    required this.data,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });

  final ShellNavItem data;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  /// Collapsed, the icon is all there is to go on, so the label it replaced
  /// stays reachable as a tooltip.
  @override
  Widget build(BuildContext context) {
    final foreground = selected
        ? context.colors.primary
        : context.colors.textSecondary;
    final icon = Icon(
      selected ? data.selectedIcon : data.icon,
      size: AppTheme.icon20,
      color: foreground,
    );

    final Widget button = Material(
      color: context.colors.backgroundPrimary.invisible,
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        child: AnimatedContainer(
          duration: AppTheme.interactiveDuration,
          curve: AppTheme.interactiveCurve,
          padding: EdgeInsets.symmetric(
            horizontal: collapsed ? 0 : AppTheme.space14,
            vertical: AppTheme.space10,
          ),
          decoration: BoxDecoration(
            color: selected
                ? context.colors.primaryHighlight
                : context.colors.primaryHighlight.invisible,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          ),
          child: collapsed
              ? Center(
                  child: NoticeDot(
                    visible: data.count > 0,
                    ground: context.colors.backgroundPrimary,
                    child: icon,
                  ),
                )
              : Row(
                  children: [
                    icon,
                    const SizedBox(width: AppTheme.space12),
                    Expanded(
                      child: Text(
                        data.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.colors.uiStyle.copyWith(
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: foreground,
                        ),
                      ),
                    ),
                    if (data.count > 0) AppBadge.count(data.count),
                  ],
                ),
        ),
      ),
    );

    return collapsed ? Tooltip(message: data.label, child: button) : button;
  }
}

/// The small caption over the sessions in a desktop rail. Nothing collapsed:
/// a hairline says the same without words.
class SidebarSectionLabel extends StatelessWidget {
  const SidebarSectionLabel(this.label, {super.key, required this.collapsed});

  final String label;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.space14,
          vertical: AppTheme.space8,
        ),
        child: Divider(height: 1, color: context.colors.surfaceDivider),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.space14,
        AppTheme.space12,
        AppTheme.space14,
        AppTheme.space6,
      ),
      child: Text(
        label.toUpperCase(),
        style: context.colors.uiSmall.copyWith(
          fontSize: AppTheme.font11,
          letterSpacing: 0.6,
          fontWeight: FontWeight.w600,
          color: context.colors.textTertiary,
        ),
      ),
    );
  }
}
