import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/session_tab.dart';
import '../../models/ssh_profile.dart';
import '../../providers/ssh_connection_provider.dart' show ConnectionStatus;
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import '../ui/app_dropdown.dart';
import 'session_tab_pill.dart';
import 'session_view.dart';
import 'tab_menu_parts.dart';

/// Type size of a tab's name, and the line height it is set at. The strip's
/// own height is derived from these in `terminalTabBarHeight` rather than
/// written down separately - two numbers that have to agree but are declared
/// apart only agree until one of them is edited.
const kTabNameSize = kSessionTabNameSize;
const kTabLineHeight = kSessionTabLineHeight;

/// Vertical padding inside a tab pill.
const kTabPillPaddingY = kSessionTabPillPaddingY;

/// One tab's pill: the avatar ringed in its connection status, the name, the
/// view-mode badge and the overflow menu.
///
/// Collapsed, there is room for the avatar and nothing else, which still
/// carries the status ring so what a tab says about its connection
/// survives the collapse; the rest moves into the tooltip - the only thing
/// left that can tell two tabs apart once the name and the server are gone
/// from the rail. That tooltip's trigger is manual rather than long-press:
/// a long press on a tab is how it is picked up and reordered, and a
/// tooltip that also answers to one would win that gesture off the rail's
/// list, so collapsed tabs could not be dragged at all - hovering still
/// shows it, and it is still what a screen reader announces.
///
/// In a phone's strip only the open tab carries its menu and says which view
/// it is on, so the others are a name each and more of them fit; one left on
/// its files still says so.
///
/// The name reads "session - server": the session name tells two shells on
/// the same host apart, the server name trails it dimmer. `maxLines`
/// matters as much as the ellipsis: without it a long name wraps and
/// everything beside it stops lining up with the text, and in the rail it
/// also pushes the status badge and menu button all the way to its right
/// edge instead of leaving them stranded right after a short name.
///
/// The menu's button is as tall as the tab and wider than its icon, and a
/// right click anywhere on the tab opens the same menu.
class TerminalTabPill<T> extends StatefulWidget {
  const TerminalTabPill({
    super.key,
    required this.sessionId,
    required this.profile,
    required this.status,
    required this.sessionName,
    required this.displayName,
    required this.mode,
    required this.isActive,
    required this.stretch,
    this.collapsed = false,
    this.unread = false,
    required this.menuItems,
    required this.onTap,
    required this.onMenuAction,
  });

  final String sessionId;
  final SshProfile profile;
  final ConnectionStatus status;

  /// The persistent session's own name, when it has one - `null` otherwise.
  final String? sessionName;
  final String displayName;
  final SessionViewMode mode;
  final bool isActive;
  final bool stretch;
  final bool collapsed;

  /// A notification came from this session since it was last on screen.
  final bool unread;

  final List<DropdownItem<T>> menuItems;
  final VoidCallback onTap;
  final ValueChanged<T> onMenuAction;

  @override
  State<TerminalTabPill<T>> createState() => _TerminalTabPillState<T>();
}

/// Width of the menu button's tap target, the icon centred in it.
const kTabMenuButtonWidth = 40.0;

/// How wide the tab menu opens, from the strip and from Quick actions alike.
const kTabMenuWidth = 280.0;

class _TerminalTabPillState<T> extends State<TerminalTabPill<T>> {
  final _openMenu = ValueNotifier(0);

  @override
  void dispose() {
    _openMenu.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TerminalTabPill(
      :sessionId,
      :profile,
      :status,
      :displayName,
      :mode,
      :isActive,
      :stretch,
      :collapsed,
      :unread,
      :menuItems,
      :onTap,
      :onMenuAction,
    ) = widget;
    final theme = Theme.of(context);
    final activeText = theme.colorScheme.onSurface;
    final inactiveText = activeText.withValues(alpha: 0.55);
    final quiet = !isActive && !stretch && !isDesktopPlatform;
    final tab = SessionTabPill(
      sessionId: sessionId,
      profile: profile,
      statusColor: sessionStatusColor(context, status),
      displayName: displayName,
      sessionName: widget.sessionName,
      isActive: isActive,
      collapsed: collapsed,
      unread: unread,
      stretch: stretch,
      onTap: onTap,
      trailing: [
        if (status == ConnectionStatus.connected &&
            !profile.isLocal &&
            (!quiet || mode == SessionViewMode.sftp))
          ViewModeBadge(
            key: ValueKey('viewModeBadge-$sessionId'),
            mode: mode,
            idleColor: isActive
                ? activeText.withValues(alpha: 0.6)
                : inactiveText,
          ),
        if (!quiet)
          AppActionDropdown<T>(
            key: ValueKey('tabMenu-$sessionId'),
            width: kTabMenuWidth,
            items: menuItems,
            onSelected: onMenuAction,
            openDropdownListenable: _openMenu,
            child: SizedBox(
              width: kTabMenuButtonWidth,
              child: Center(
                child: Icon(
                  PhosphorIconsRegular.dotsThreeVertical,
                  size: AppTheme.icon16,
                  color: isActive
                      ? activeText.withValues(alpha: 0.7)
                      : inactiveText,
                ),
              ),
            ),
          ),
      ],
    );

    final clickable = GestureDetector(
      onSecondaryTap: quiet ? onTap : () => _openMenu.value++,
      child: tab,
    );
    if (!collapsed) return clickable;
    final sessionName = widget.sessionName;
    return Tooltip(
      message: sessionName != null
          ? '${SessionTab.displayName(sessionName)} - $displayName'
          : displayName,
      triggerMode: TooltipTriggerMode.manual,
      child: clickable,
    );
  }
}

/// Says which of the two views a tab is on, and nothing more.
///
/// Deliberately not a button: it sits right beside the tab's menu, and a tap
/// target that close to another one is as likely to be hit by accident as on
/// purpose. Switching is the segmented control inside that menu.
class ViewModeBadge extends StatelessWidget {
  const ViewModeBadge({super.key, required this.mode, required this.idleColor});

  final SessionViewMode mode;

  /// Same weight whichever view the tab is on - it reports state, it is not
  /// an alert, and accenting one of two ordinary modes only makes the strip
  /// look like something needs attention.
  final Color idleColor;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    return Tooltip(
      message: modeLabel(t, mode),
      child: SizedBox.square(
        dimension: 20,
        child: Center(
          child: AnimatedSwitcher(
            duration: AppTheme.motionFast,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(scale: animation, child: child),
            ),
            child: Icon(
              modeIcons[mode]!.$1,
              key: ValueKey(mode),
              size: AppTheme.icon14,
              color: idleColor,
            ),
          ),
        ),
      ),
    );
  }
}
