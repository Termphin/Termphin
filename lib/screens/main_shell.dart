import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:uuid/uuid.dart';

import '../i18n/strings.g.dart';
import '../models/active_session.dart';
import '../models/ssh_profile.dart';
import '../models/tunnel.dart';
import '../providers/anonymize_provider.dart';
import '../providers/ssh_session_manager_provider.dart';
import '../providers/terminal_overlay_provider.dart';
import '../providers/tunnels_provider.dart';
import '../services/analytics/analytics_service.dart';
import '../services/app/app_commands.dart';
import '../services/app/identity_anonymizer.dart';
import '../services/app/manual_urls.dart';
import '../services/platform/desktop_window.dart';
import '../services/settings/sidebar_settings.dart';
import '../services/settings/terminal_settings.dart';
import '../services/ssh/ssh_session_manager.dart';
import '../theme/theme.dart';
import '../utils/platform_info.dart';
import '../widgets/profiles/profile_avatar.dart';
import '../widgets/profiles/profile_form_dialog.dart';
import '../widgets/settings/analytics_ask_card.dart';
import '../widgets/settings/manual_link.dart';
import '../widgets/shell/nav_rail.dart';
import '../widgets/shell/sidebar_session_row.dart';
import '../widgets/terminal/add_session_sheet.dart';
import '../widgets/terminal/notice_dot.dart';
import '../widgets/terminal/session_tab_pill.dart';
import '../widgets/terminal/terminal_scheme_theme.dart';
import '../widgets/tunnels/tunnel_card.dart';
import '../widgets/ui/app_badge.dart';
import '../widgets/ui/app_sheet.dart';
import '../widgets/ui/fade_over_color.dart';
import '../widgets/ui/large_title_scaffold.dart';
import '../widgets/ui/section_navigator.dart';
import '../widgets/window/app_menu.dart';
import '../widgets/window/shortcuts_dialog.dart';
import 'home_screen.dart';
import 'keys/key_manager_screen.dart';
import 'search/global_search_launcher.dart';
import 'settings/settings_screen.dart';
import 'snippets/snippets_screen.dart';
import 'terminal/state/split_layout.dart';
import 'terminal/terminal_screen.dart';
import 'tunnels/tunnels_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

/// Reusing an already-visible terminal strip only gains a tab; tearing it
/// down and remounting from `initState` would restart every other tab's
/// connection along with it. Only a cold `TerminalScreen` with no live state
/// behind it - first launch, or right after the strip fully closed - gets a
/// fresh key so `initState` has something to build.
///
/// With nothing left to intercept, back belongs to Android: a blanket
/// `canPop: false` reports "framework handles back" for the whole app and
/// costs the system its predictive back-to-home animation.
class _MainShellState extends ConsumerState<MainShell>
    with SingleTickerProviderStateMixin {
  late final SshSessionManager _manager = ref.read(sshSessionManagerProvider);

  int _currentIndex = 0;

  /// Per-tab scroll state for the mobile bottom bar: docked flat at the foot
  /// of the screen while at the top of a list and lifted into a floating
  /// capsule once content scrolls beneath it.
  final List<bool> _navFloating = List.filled(_screens.length, false);

  static const _tunnelsIndex = 1;

  static const _screens = <Widget>[
    HomeScreen(),
    TunnelsScreen(),
    SnippetsScreen(),
    KeyManagerScreen(),
    SettingsScreen(),
  ];

  /// Screen views for the destinations are reported from here rather than
  /// from each screen's `initState`: all of them are mounted at once behind
  /// [_AnimatedNavBody], so a per-screen hook would report every one of them
  /// on the first frame and never again.
  static const _screenNames = <AnalyticsScreen>[
    AnalyticsScreen.home,
    AnalyticsScreen.tunnels,
    AnalyticsScreen.snippets,
    AnalyticsScreen.keyManager,
    AnalyticsScreen.settings,
  ];

  (String, SshProfile)? _terminalSession;
  SiblingScope _siblingScope = SiblingScope.all;
  bool _terminalVisible = false;
  GlobalKey<TerminalScreenState> _terminalKey =
      GlobalKey<TerminalScreenState>();

  /// Brings the terminal up over the tabs and takes it back down, along
  /// Material's shared Z axis: the tabs drift away and fade out, then the
  /// terminal comes forward and fades in; hiding plays it back, quicker. The
  /// two never fade at the same time, so nothing is ever half of each - which
  /// is what lets [FadeOverColorTransition] do the fading with a plain
  /// colour instead of an offscreen layer per frame. A
  /// closed strip is only dropped once it has gone, so closing animates too.
  late final AnimationController _terminalMotion;
  late final Animation<double> _terminalCurve = CurvedAnimation(
    parent: _terminalMotion,
    curve: Easing.emphasizedDecelerate,
    reverseCurve: Easing.emphasizedAccelerate,
  );

  /// The terminal fades in over the last part of the way in, after the tabs
  /// are gone, and out over the first part of the way back.
  late final Animation<double> _terminalFade = CurvedAnimation(
    parent: _terminalMotion,
    curve: const Interval(_handover, 1, curve: Curves.easeOut),
    reverseCurve: const Interval(1 - _handover, 1, curve: Curves.easeIn),
  );

  /// The tabs fade out over the first part of the way in and back in over
  /// the last part of the way back - the mirror of [_terminalFade].
  late final Animation<double> _backgroundFade = ReverseAnimation(
    CurvedAnimation(
      parent: _terminalMotion,
      curve: const Interval(0, _handover, curve: Curves.easeIn),
      reverseCurve: const Interval(0, 1 - _handover, curve: Curves.easeOut),
    ),
  );
  late final Animation<double> _terminalScale = Tween(
    begin: _zDepth,
    end: 1.0,
  ).animate(_terminalCurve);
  late final Animation<double> _backgroundScale = Tween(
    begin: 1.0,
    end: 2 - _zDepth,
  ).animate(_terminalCurve);

  /// Where along the motion one screen hands over to the other.
  static const double _handover = 0.3;

  /// How far back the terminal starts, as a scale; the tabs move forward by
  /// the same step, so both read as one camera moving along the axis.
  static const double _zDepth = 0.92;

  /// Bumped whenever the terminal is asked back, so a close still waiting
  /// for its exit to finish knows not to drop the strip after all.
  var _closeGeneration = 0;

  void _animateTerminal({required bool visible}) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _terminalMotion.value = visible ? 1 : 0;
    } else if (visible) {
      unawaited(_terminalMotion.forward());
    } else {
      unawaited(_terminalMotion.reverse());
    }
  }

  /// Starts the terminal's entrance one frame late. The frame a terminal is
  /// requested in is the one that builds it - a new screen, a new tab, its
  /// connection set up - and an entrance started in it would spend its
  /// first frames waiting on that. Built first, still invisible, the motion
  /// then has every frame to itself.
  void _animateTerminalAfterBuild() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _terminalVisible) _animateTerminal(visible: true);
    });
  }

  /// A session asked for before there was a shell to show it - by a tapped
  /// notification that started the app - is what the shell opens on, with no
  /// home screen before it. Otherwise it opens on the session that is still
  /// live, or on the home screen.
  @override
  void initState() {
    super.initState();
    final requested = ref.read(terminalOverlayProvider);
    final restored = _manager.lastActiveSession;
    if (requested != null) {
      _terminalSession = (requested.$1, requested.$2);
      _siblingScope = requested.$3;
      _terminalVisible = true;
    } else if (restored != null) {
      _terminalSession = (restored.id, restored.profile);
      _terminalVisible = true;
    }
    _terminalMotion = AnimationController(
      vsync: this,
      duration: AppTheme.motionPage,
      reverseDuration: AppTheme.motionPageReverse,
      value: _terminalVisible ? 1 : 0,
    );
    unawaited(
      AnalyticsService.instance.screen(
        _terminalVisible ? AnalyticsScreen.terminal : _screenNames.first,
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncWindowTitle();
      _syncTerminalOnScreen();
    });
    _registerCommands();
  }

  final _unregisterCommands = <VoidCallback>[];

  /// What the shell answers of the desktop's shortcuts and menus: going
  /// places, and - while a session is on screen - the terminal's own, handed
  /// to the strip.
  ///
  /// A new session with no strip on screen opens the same picker the
  /// terminal opens, so a session is asked for in one place wherever it is
  /// asked from. The zoom commands work with or without a session on screen,
  /// since the terminal's text size is one preference wherever it is changed
  /// from.
  void _registerCommands() {
    void on(AppCommand command, bool Function(int? argument) handler) =>
        _unregisterCommands.add(
          AppCommands.instance.register(command, handler),
        );

    void available(AppCommand command, bool Function() check) =>
        _unregisterCommands.add(
          AppCommands.instance.registerAvailability(command, check),
        );

    TerminalScreenState? liveTerminal() =>
        _terminalVisible ? _terminalKey.currentState : null;

    bool terminal(void Function(TerminalScreenState state) action) {
      final state = liveTerminal();
      if (state == null) return false;
      action(state);
      return true;
    }

    on(AppCommand.globalSearch, (_) {
      final ctx = _commandContext();
      if (ctx == null) return false;
      unawaited(openGlobalSearch(ctx, heroTag: 'globalSearch-shortcut'));
      return true;
    });
    on(AppCommand.newMachine, (_) {
      final ctx = _commandContext();
      if (ctx == null) return false;
      unawaited(
        pushAppForm<void>(ctx, builder: (_) => const ProfileFormDialog()),
      );
      return true;
    });
    on(AppCommand.openSettings, (_) {
      _selectSection(_screens.length - 1);
      return true;
    });
    on(AppCommand.toggleSidebar, (_) {
      final setting = _terminalVisible
          ? terminalRailSetting(context)
          : sidebarCollapsedSetting;
      unawaited(setting.set(!setting.value));
      return true;
    });
    on(AppCommand.showShortcuts, (_) {
      final ctx = _commandContext();
      if (ctx == null) return false;
      unawaited(showShortcutsDialog(ctx));
      return true;
    });
    on(AppCommand.openManual, (_) {
      final ctx = _commandContext();
      if (ctx == null) return false;
      unawaited(openManual(ctx, ManualPage.home));
      return true;
    });
    on(AppCommand.newSession, (_) {
      final state = liveTerminal();
      if (state != null) {
        state.newSession();
        return true;
      }
      final ctx = _commandContext();
      if (ctx == null) return false;
      final overlay = ref.read(terminalOverlayProvider.notifier);
      unawaited(
        showAppSheet<void>(
          context: ctx,
          handle: false,
          builder: (sheetCtx) => AddSessionSheetContent(
            profiles: sessionPickerProfiles(ref, Translations.of(ctx)),
            resumableFor: _manager.resumableTabsForProfile,
            onSelect: (profile) {
              Navigator.of(sheetCtx).pop();
              overlay.show(
                const Uuid().v4(),
                profile,
                scope: SiblingScope.none,
              );
            },
            onAttach: (tabId, profile) {
              Navigator.of(sheetCtx).pop();
              overlay.show(tabId, profile, scope: SiblingScope.none);
            },
          ),
        ),
      );
      return true;
    });
    on(AppCommand.closeTab, (_) => terminal((s) => s.closeActiveTab()));
    on(AppCommand.nextTab, (_) => terminal((s) => s.selectRelativeTab(1)));
    on(AppCommand.previousTab, (_) => terminal((s) => s.selectRelativeTab(-1)));
    on(
      AppCommand.selectTab,
      (index) => terminal((s) => s.selectTabAt(index ?? 0)),
    );
    on(
      AppCommand.findInTerminal,
      (_) => terminal((s) => s.findInActiveSession()),
    );
    on(
      AppCommand.uploadFile,
      (_) => terminal((s) => s.uploadToActiveSession()),
    );
    on(
      AppCommand.typePassword,
      (_) => terminal((s) => s.typePasswordInActiveSession()),
    );
    on(AppCommand.toggleFiles, (_) => terminal((s) => s.toggleActiveFiles()));
    on(AppCommand.endSession, (_) => terminal((s) => s.endActiveSession()));
    on(AppCommand.zoomIn, (_) => _zoomTerminal(1));
    on(AppCommand.zoomOut, (_) => _zoomTerminal(-1));
    on(AppCommand.zoomReset, (_) {
      unawaited(terminalSettings.fontSize.set(kTerminalDefaultFontSize));
      return true;
    });
    on(AppCommand.splitRight, (_) => terminal((s) => s.splitRight()));
    on(AppCommand.splitDown, (_) => terminal((s) => s.splitDown()));
    on(
      AppCommand.focusPaneLeft,
      (_) => terminal((s) => s.focusPane(SplitDirection.left)),
    );
    on(
      AppCommand.focusPaneRight,
      (_) => terminal((s) => s.focusPane(SplitDirection.right)),
    );
    on(
      AppCommand.focusPaneUp,
      (_) => terminal((s) => s.focusPane(SplitDirection.up)),
    );
    on(
      AppCommand.focusPaneDown,
      (_) => terminal((s) => s.focusPane(SplitDirection.down)),
    );
    on(
      AppCommand.resizePaneLeft,
      (_) => terminal((s) => s.nudgePane(SplitDirection.left)),
    );
    on(
      AppCommand.resizePaneRight,
      (_) => terminal((s) => s.nudgePane(SplitDirection.right)),
    );
    on(
      AppCommand.resizePaneUp,
      (_) => terminal((s) => s.nudgePane(SplitDirection.up)),
    );
    on(
      AppCommand.resizePaneDown,
      (_) => terminal((s) => s.nudgePane(SplitDirection.down)),
    );
    on(AppCommand.zoomPane, (_) => terminal((s) => s.toggleZoomPane()));

    available(
      AppCommand.focusPaneLeft,
      () => liveTerminal()?.canFocusPane(SplitDirection.left) ?? false,
    );
    available(
      AppCommand.focusPaneRight,
      () => liveTerminal()?.canFocusPane(SplitDirection.right) ?? false,
    );
    available(
      AppCommand.focusPaneUp,
      () => liveTerminal()?.canFocusPane(SplitDirection.up) ?? false,
    );
    available(
      AppCommand.focusPaneDown,
      () => liveTerminal()?.canFocusPane(SplitDirection.down) ?? false,
    );
    available(
      AppCommand.resizePaneLeft,
      () => liveTerminal()?.canResizePane(SplitDirection.left) ?? false,
    );
    available(
      AppCommand.resizePaneRight,
      () => liveTerminal()?.canResizePane(SplitDirection.right) ?? false,
    );
    available(
      AppCommand.resizePaneUp,
      () => liveTerminal()?.canResizePane(SplitDirection.up) ?? false,
    );
    available(
      AppCommand.resizePaneDown,
      () => liveTerminal()?.canResizePane(SplitDirection.down) ?? false,
    );
    available(
      AppCommand.zoomPane,
      () => liveTerminal()?.canZoomPane() ?? false,
    );
    available(
      AppCommand.toggleFiles,
      () => !(liveTerminal()?.activeSessionIsLocal ?? false),
    );
    available(
      AppCommand.uploadFile,
      () => !(liveTerminal()?.activeSessionIsLocal ?? false),
    );
  }

  bool _zoomTerminal(double delta) {
    final size = terminalSettings.fontSize.value + delta;
    unawaited(
      terminalSettings.fontSize.set(
        size.clamp(kTerminalMinFontSize, kTerminalMaxFontSize).toDouble(),
      ),
    );
    return true;
  }

  /// Where a command opens what it opens: the section on screen, so a page
  /// lands beside the sidebar, or the app's own context otherwise.
  BuildContext? _commandContext() {
    if (!mounted) return null;
    if (!_terminalVisible) {
      final section = _sectionKeys[_currentIndex].currentContext;
      if (section != null) return section;
    }
    return context;
  }

  @override
  void dispose() {
    for (final unregister in _unregisterCommands) {
      unregister();
    }
    _terminalMotion.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index != 0) AnalyticsService.instance.dismissAsk();
    if (index != _currentIndex) {
      unawaited(AnalyticsService.instance.screen(_screenNames[index]));
    }
    setState(() => _currentIndex = index);
  }

  /// Drives the mobile bottom bar from each tab's primary vertical scroll
  /// view: docks flat at the top and lifts into a floating capsule once
  /// scrolled away from it.
  bool _onBodyScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final i = _currentIndex;
    final pixels = notification.metrics.pixels;

    var floating = _navFloating[i];
    if (pixels > AppTheme.space12) {
      floating = true;
    } else if (pixels <= AppTheme.space4) {
      floating = false;
    }

    if (floating != _navFloating[i]) {
      setState(() => _navFloating[i] = floating);
    }
    return false;
  }

  /// The tab the terminal was covering comes back into view when it goes
  /// away, which is a screen view like any other.
  void _reportCurrentTab() {
    unawaited(AnalyticsService.instance.screen(_screenNames[_currentIndex]));
  }

  /// The window's own title, which the taskbar and the window switcher show:
  /// the machine on screen, or just the app.
  void _syncWindowTitle() {
    terminalOnScreen.value = _terminalVisible;
    final session = _terminalVisible ? _terminalSession : null;
    if (session == null) {
      unawaited(DesktopWindow.instance.setTitle('Termphin'));
      return;
    }
    final name = ref.read(anonymizeProvider)
        ? IdentityAnonymizer.name(session.$2.id)
        : session.$2.name;
    unawaited(DesktopWindow.instance.setTitle('$name - Termphin'));
  }

  void _hideTerminal() {
    _terminalKey.currentState?.blurAll();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    setState(() {
      _terminalVisible = false;
    });
    _animateTerminal(visible: false);
    _syncWindowTitle();
    _syncTerminalOnScreen();
    _reportCurrentTab();
    ref.read(terminalOverlayProvider.notifier).hide();
  }

  void _onTerminalClose() {
    setState(() => _terminalVisible = false);
    _animateTerminal(visible: false);
    final generation = ++_closeGeneration;
    void drop() {
      if (!mounted || generation != _closeGeneration || _terminalVisible) {
        return;
      }
      setState(() {
        _terminalSession = null;
        _terminalKey = GlobalKey<TerminalScreenState>();
      });
    }

    if (_terminalMotion.isDismissed) {
      drop();
    } else {
      _terminalMotion.reverse().whenCompleteOrCancel(drop);
    }
    _syncWindowTitle();
    _syncTerminalOnScreen();
    _reportCurrentTab();
    ref.read(terminalOverlayProvider.notifier).hide();
  }

  /// How many tabs the terminal strip will hold when the session dock brings
  /// [sessionId] to the front: a mounted strip keeps its own tabs and only
  /// adds [sessionId] if absent, whereas a closed strip restores all
  /// restorable tabs from disk.
  int _dockSessionCount(String sessionId) {
    final terminal = _terminalKey.currentState;
    if (terminal != null) return terminal.dockStripSize(sessionId);
    return _manager.restoreStripSize(sessionId);
  }

  /// Tells the session manager whether the terminal is what is on screen,
  /// which is what decides if a program's notification is news.
  void _syncTerminalOnScreen() {
    _manager.terminalOnScreen = _terminalVisible;
  }

  /// The tunnels that are on, as of this build.
  List<Tunnel> _tunnelsOn = const [];

  /// The way to the tunnels that are on, next to the way back to a session.
  /// Not over the list of them, and not on a desktop, where the sidebar
  /// counts them.
  VoidCallback? get _openTunnels =>
      _tunnelsOn.isEmpty ||
          isDesktopPlatform ||
          _terminalVisible ||
          _currentIndex == _tunnelsIndex
      ? null
      : () => _selectSection(_tunnelsIndex);

  List<ShellNavItem> _navItems(Translations t) => [
    ShellNavItem(
      label: t.nav.home,
      icon: PhosphorIconsRegular.terminal,
      selectedIcon: PhosphorIconsFill.terminal,
    ),
    ShellNavItem(
      label: t.nav.tunnels,
      icon: PhosphorIconsRegular.arrowsLeftRight,
      selectedIcon: PhosphorIconsFill.arrowsLeftRight,
      count: isDesktopPlatform ? _tunnelsOn.length : 0,
    ),
    ShellNavItem(
      label: t.nav.snippets,
      icon: PhosphorIconsRegular.codeBlock,
      selectedIcon: PhosphorIconsFill.codeBlock,
    ),
    ShellNavItem(
      label: t.nav.keys,
      icon: PhosphorIconsRegular.key,
      selectedIcon: PhosphorIconsFill.key,
    ),
    ShellNavItem(
      label: t.nav.settings,
      icon: PhosphorIconsRegular.gearSix,
      selectedIcon: PhosphorIconsFill.gearSix,
    ),
  ];

  Widget _buildMobileScaffold(Translations t) {
    return Scaffold(
      extendBody: true,
      body: NotificationListener<ScrollNotification>(
        onNotification: _onBodyScroll,
        child: Stack(
          children: [
            _AnimatedNavBody(currentIndex: _currentIndex, children: _screens),
            _AnalyticsAskOverlay(
              visible: _currentIndex == 0 && !_terminalVisible,
            ),
          ],
        ),
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: _manager,
        builder: (context, _) {
          final manager = _manager;
          final dockSession = manager.lastSession;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _BottomNavBar(
                key: const ValueKey('bottomNavBar'),
                currentIndex: _currentIndex,
                onSelected: _selectTab,
                items: _navItems(t),
                floating: _navFloating[_currentIndex],
                dock: !_terminalVisible && dockSession != null
                    ? _SessionDock(
                        session: dockSession,
                        sessionCount: _dockSessionCount(dockSession.id),
                        embedded: true,
                        onTap: () => ref
                            .read(terminalOverlayProvider.notifier)
                            .show(dockSession.id, dockSession.profile),
                      )
                    : null,
                tunnelDock: switch (_openTunnels) {
                  final open? => _TunnelDock(
                    tunnels: _tunnelsOn,
                    embedded: true,
                    onTap: open,
                  ),
                  null => null,
                },
              ),
            ],
          );
        },
      ),
    );
  }

  /// One navigator per section on a desktop, so a page opened from a list
  /// or a settings row stays beside the sidebar. Keyed so a click on the
  /// section already selected can take it back to its root.
  final _sectionKeys = List.generate(
    _screens.length,
    (_) => GlobalKey<SectionNavigatorState>(),
  );

  void _selectSection(int index) {
    if (index == _currentIndex && !_terminalVisible) {
      _sectionKeys[index].currentState?.popToRoot();
    }
    if (_terminalVisible) _hideTerminal();
    _selectTab(index);
  }

  List<Widget> _sectionBodies(Translations t) {
    if (!isDesktopPlatform) return _screens;
    final items = _navItems(t);
    return [
      for (var i = 0; i < _screens.length; i++)
        SectionNavigator(
          key: _sectionKeys[i],
          label: items[i].label,
          active: i == _currentIndex && !_terminalVisible,
          child: _screens[i],
        ),
    ];
  }

  /// The rail already covers the left edge, cutout and all, but the screens
  /// beside it would still read the window's own left inset off
  /// `MediaQuery` - `Scaffold` passes left/right padding straight through to
  /// its body, and every `AppBar` re-applies it via its own `SafeArea`. Left
  /// unremoved, each screen would indent itself a second time for a cutout
  /// it is nowhere near, so its content would sit further from the rail than
  /// from the right edge.
  Widget _buildDesktopScaffold(Translations t) {
    final desktop = isDesktopPlatform;
    return Scaffold(
      body: Row(
        children: [
          ListenableBuilder(
            listenable: _manager,
            builder: (context, _) {
              final manager = _manager;
              final dockSession = desktop ? null : manager.lastSession;
              return SidebarBuilder(
                builder: (context, collapsed) => _Sidebar(
                  key: const ValueKey('sidebarNav'),
                  currentIndex: _currentIndex,
                  onSelected: _selectSection,
                  items: _navItems(t),
                  collapsed: collapsed,
                  dockSession: !_terminalVisible ? dockSession : null,
                  dockSessionCount: dockSession != null
                      ? _dockSessionCount(dockSession.id)
                      : 0,
                  onDockTap: dockSession == null
                      ? null
                      : () => ref
                            .read(terminalOverlayProvider.notifier)
                            .show(dockSession.id, dockSession.profile),
                  tunnels: _tunnelsOn,
                  onTunnelsTap: _openTunnels,
                  sessions: desktop ? manager.restorableTabs : const [],
                  onSessionTap: (session) => ref
                      .read(terminalOverlayProvider.notifier)
                      .show(session.id, session.profile),
                ),
              );
            },
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              child: Stack(
                children: [
                  _AnimatedNavBody(
                    currentIndex: _currentIndex,
                    covered: desktop && _terminalVisible,
                    children: _sectionBodies(t),
                  ),
                  _AnalyticsAskOverlay(
                    visible: _currentIndex == 0 && !_terminalVisible,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// What the title bar's menus hold for where the user is: the session's
  /// while one is on screen, the list's on a list. A section with nothing
  /// of its own to offer adds no menu rather than an empty one.
  List<AppMenu> _contextMenus(Translations t) {
    if (_terminalVisible) {
      return _terminalKey.currentState?.menus(t) ?? const [];
    }
    if (_currentIndex != 0) return const [];
    return [
      AppMenu(t.window.menuMachines, [
        [
          AppMenuItem.command(
            t,
            AppCommand.newMachine,
            icon: PhosphorIconsRegular.plus,
          ),
          AppMenuItem.command(
            t,
            AppCommand.newSession,
            icon: PhosphorIconsRegular.terminalWindow,
          ),
        ],
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    _tunnelsOn = ref.watch(tunnelsOnProvider);

    ref.listen(terminalOverlayProvider, (prev, next) {
      if (next != null) {
        final hasLiveScreen = _terminalKey.currentState != null;
        _closeGeneration++;
        AnalyticsService.instance.dismissAsk();
        setState(() {
          _terminalSession = (next.$1, next.$2);
          _siblingScope = next.$3;
          _terminalVisible = true;
          if (!hasLiveScreen) {
            _terminalKey = GlobalKey<TerminalScreenState>();
          }
        });
        _syncWindowTitle();
        if (hasLiveScreen) {
          _terminalKey.currentState?.openSession(next.$1, next.$2);
        }
        if (next.atOnce) {
          _terminalMotion.value = 1;
        } else {
          _animateTerminalAfterBuild();
        }
        _syncTerminalOnScreen();
        unawaited(AnalyticsService.instance.screen(AnalyticsScreen.terminal));
      }
    });

    return PopScope(
      canPop: !_terminalVisible && _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_terminalVisible) {
          final handled = _terminalKey.currentState?.handleBack() ?? false;
          if (handled) return;
          _hideTerminal();
          return;
        }
        if (_currentIndex != 0) {
          _selectTab(0);
        }
      },
      child: ContextMenuScope(
        active: isDesktopPlatform,
        menus: _contextMenus,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: context.colors.backgroundPrimary),
            FadeOverColorTransition(
              opacity: _backgroundFade,
              color: context.colors.backgroundPrimary,
              child: ScaleTransition(
                scale: _backgroundScale,
                child: RepaintBoundary(
                  child: isWideLayout(context)
                      ? _buildDesktopScaffold(t)
                      : _buildMobileScaffold(t),
                ),
              ),
            ),
            if (_terminalSession != null)
              IgnorePointer(
                ignoring: !_terminalVisible,
                child: FadeOverColorTransition(
                  opacity: _terminalFade,
                  color: context.colors.backgroundPrimary,
                  child: ScaleTransition(
                    scale: _terminalScale,
                    child: RepaintBoundary(
                      child: TerminalSchemeTheme(
                        child: TerminalScreen(
                          key: _terminalKey,
                          initialSessionId: _terminalSession!.$1,
                          initialProfile: _terminalSession!.$2,
                          siblingScope: _siblingScope,
                          onClose: _onTerminalClose,
                          onHide: _hideTerminal,
                          navItems: isDesktopPlatform ? _navItems(t) : const [],
                          onNavigate: _selectSection,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SessionDock extends ConsumerWidget {
  const _SessionDock({
    required this.session,
    required this.sessionCount,
    required this.onTap,
    this.collapsed = false,
    this.embedded = false,
  });

  final ActiveSessionView session;
  final int sessionCount;
  final VoidCallback onTap;

  /// Icons-only, for a collapsed rail. The bottom-nav dock is never
  /// collapsed, so this only ever comes from [_Sidebar].
  final bool collapsed;

  /// Inside the bottom bar's panel, which draws the ground and the edges:
  /// no fill and no rule of its own.
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final shouldRestore = session.dropped;
    final anonymize = ref.watch(anonymizeProvider);
    final displayName = anonymize
        ? IdentityAnonymizer.name(session.profile.id)
        : session.profile.name;
    final displayUsername = anonymize
        ? IdentityAnonymizer.username(session.profile.id)
        : session.profile.username;
    final displayHost = anonymize
        ? IdentityAnonymizer.host(session.profile.id)
        : session.profile.host;
    final manager = ref.read(sshSessionManagerProvider);
    final avatar = ListenableBuilder(
      listenable: manager,
      builder: (context, _) => NoticeDot(
        visible: manager.hasAnyUnreadNotice,
        ground: embedded
            ? context.colors.surfaceCard
            : context.colors.surfaceElevated,
        child: ProfileAvatar(
          iconName: session.profile.iconName,
          colorHex: session.profile.colorHex,
          isActive: !shouldRestore,
          size: 34,
        ),
      ),
    );
    return Tooltip(
      message: shouldRestore
          ? t.session.attach
          : t.profiles.returnToSession(name: displayName),
      child: Material(
        color: embedded
            ? context.colors.surfaceCard.invisible
            : context.colors.surfaceElevated,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            height: 58,
            padding: EdgeInsets.symmetric(
              horizontal: collapsed ? AppTheme.space8 : AppTheme.space14,
            ),
            decoration: BoxDecoration(
              border: embedded
                  ? null
                  : Border(
                      top: BorderSide(color: context.colors.surfaceBorder),
                    ),
            ),
            child: collapsed
                ? Center(child: avatar)
                : Row(
                    children: [
                      avatar,
                      const SizedBox(width: AppTheme.space10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: AppTheme.space2),
                            Text(
                              shouldRestore
                                  ? t.session.restoreDock(
                                      target: '$displayUsername@$displayHost',
                                    )
                                  : '$displayUsername@$displayHost',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.colors.uiSmall.copyWith(
                                color: shouldRestore
                                    ? context.colors.warning
                                    : context.colors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (sessionCount > 1) ...[
                        AppBadge.count(sessionCount),
                        const SizedBox(width: AppTheme.space10),
                      ],
                      Icon(
                        shouldRestore
                            ? PhosphorIconsFill.arrowClockwise
                            : PhosphorIconsFill.terminalWindow,
                        size: AppTheme.icon18,
                        color: shouldRestore
                            ? context.colors.warning
                            : context.colors.textSecondary,
                      ),
                      const SizedBox(width: AppTheme.space4),
                      Icon(
                        PhosphorIconsRegular.caretRight,
                        size: AppTheme.icon14,
                        color: context.colors.textTertiary,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// How many tunnels are on, which ones, and whether one of them is waiting
/// for its connection. A slimmer row than the session's: it is a count to
/// glance at, and the session under it is what is gone back to.
class _TunnelDock extends ConsumerWidget {
  const _TunnelDock({
    required this.tunnels,
    required this.onTap,
    this.collapsed = false,
    this.embedded = false,
  });

  final List<Tunnel> tunnels;
  final VoidCallback onTap;

  /// As on [_SessionDock].
  final bool collapsed;
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final colors = context.colors;
    final anonymize = ref.watch(anonymizeProvider);
    final waiting = tunnels.any(
      (tunnel) =>
          ref.watch(tunnelReportProvider(tunnel.id)).status ==
          TunnelStatus.waiting,
    );
    final label = t.tunnels.on(n: tunnels.length, count: tunnels.length);
    final detail = waiting
        ? t.tunnels.reconnecting
        : [
            for (final tunnel in tunnels)
              tunnelTitle(t, tunnel, anonymize: anonymize),
          ].join(', ');
    final icon = Icon(
      PhosphorIconsRegular.arrowsLeftRight,
      size: AppTheme.icon18,
      color: waiting ? colors.warning : colors.success,
    );
    return Tooltip(
      message: label,
      child: Material(
        color: embedded ? colors.surfaceCard.invisible : colors.surfaceElevated,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            height: 44,
            padding: EdgeInsets.symmetric(
              horizontal: collapsed ? AppTheme.space8 : AppTheme.space14,
            ),
            decoration: BoxDecoration(
              border: embedded
                  ? null
                  : Border(top: BorderSide(color: colors.surfaceBorder)),
            ),
            child: collapsed
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      icon,
                      const SizedBox(width: AppTheme.space4),
                      Text('${tunnels.length}', style: colors.uiSmall),
                    ],
                  )
                : Row(
                    children: [
                      SizedBox(width: 34, child: Center(child: icon)),
                      const SizedBox(width: AppTheme.space10),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            text: '$label  ',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.w600),
                            children: [
                              TextSpan(
                                text: detail,
                                style: colors.uiSmall.copyWith(
                                  color: waiting
                                      ? colors.warning
                                      : colors.textTertiary,
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppTheme.space4),
                      Icon(
                        PhosphorIconsRegular.caretRight,
                        size: AppTheme.icon14,
                        color: colors.textTertiary,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedNavBody extends StatelessWidget {
  const _AnimatedNavBody({
    required this.currentIndex,
    required this.children,
    this.covered = false,
  });

  final int currentIndex;
  final List<Widget> children;

  /// Whether something is drawn over every section - a session on a
  /// desktop - so that none of them is the page in front.
  final bool covered;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (int i = 0; i < children.length; i++)
          IgnorePointer(
            ignoring: i != currentIndex,
            child: AnimatedOpacity(
              opacity: i == currentIndex ? 1 : 0,
              duration: isDesktopPlatform ? Duration.zero : AppTheme.motionSlow,
              curve: Curves.easeOutCubic,
              child: ExcludeFocus(
                excluding: i != currentIndex || covered,
                child: TickerMode(
                  enabled: i == currentIndex && !covered,
                  child: children[i],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The tab bar on a phone: docked flush along the bottom edge while at the top
/// of a screen and lifting into a floating capsule once content scrolls
/// beneath it.
///
/// The open tab is a lighter segment that slides to whichever tab is picked -
/// the same recessed-track-and-thumb look as the app's segmented switches, so
/// the two read as one family.
class _BottomNavBar extends StatelessWidget {
  const _BottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    required this.items,
    required this.floating,
    this.dock,
    this.tunnelDock,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;
  final List<ShellNavItem> items;

  /// Whether the bar has detached from the bottom edge into a floating pill.
  final bool floating;

  /// The session dock, carried inside the bar: the capsule grows into one
  /// rounded panel with the way back to the session on top of the tabs, so
  /// the foot of the screen is one thing rather than a strip and a pill.
  final Widget? dock;

  /// The row of the tunnels that are on, over [dock].
  final Widget? tunnelDock;

  static const _inset = AppTheme.space4;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final docks = [?tunnelDock, ?dock];
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final floatBottom =
        math.max(bottomInset, AppTheme.space8) + AppTheme.space4;
    final dockBottom = bottomInset > 0 ? bottomInset : AppTheme.space8;
    final pillRadius = docks.isEmpty ? AppTheme.radiusXl : AppTheme.radiusLg;
    final outerMargin = floating
        ? EdgeInsets.fromLTRB(
            AppTheme.space16,
            AppTheme.space6,
            AppTheme.space16,
            floatBottom,
          )
        : EdgeInsets.zero;
    final outerRadius = floating
        ? BorderRadius.circular(pillRadius + AppTheme.strokeWide)
        : BorderRadius.vertical(top: Radius.circular(AppTheme.radiusMd));
    final innerRadius = floating
        ? BorderRadius.circular(pillRadius)
        : BorderRadius.vertical(top: Radius.circular(AppTheme.radiusMd));
    final tabs = SizedBox(
      height: AppTheme.bottomBarHeight - _inset * 2,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / items.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: AppTheme.interactiveDuration,
                curve: AppTheme.interactiveCurve,
                left: itemWidth * currentIndex,
                top: 0,
                bottom: 0,
                width: itemWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceOffset2,
                    borderRadius: BorderRadius.circular(
                      docks.isEmpty ? AppTheme.radiusXl : AppTheme.radiusMd,
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (int i = 0; i < items.length; i++)
                    SizedBox(
                      width: itemWidth,
                      child: _BottomNavItem(
                        data: items[i],
                        selected: currentIndex == i,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onSelected(i);
                        },
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
    return AnimatedPadding(
      duration: AppTheme.motionMedium,
      curve: AppTheme.interactiveCurve,
      padding: outerMargin,
      child: AnimatedContainer(
        duration: AppTheme.motionMedium,
        curve: AppTheme.interactiveCurve,
        decoration: BoxDecoration(
          borderRadius: outerRadius,
          border: Border.all(
            color: floating
                ? colors.backgroundPrimary
                : colors.backgroundPrimary.invisible,
            width: floating ? AppTheme.strokeWide : 0,
          ),
          boxShadow: floating ? AppTheme.floatingShadow : const [],
        ),
        child: AnimatedContainer(
          duration: AppTheme.motionMedium,
          curve: AppTheme.interactiveCurve,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.surfaceCard,
            borderRadius: innerRadius,
            border: Border.all(
              color: colors.surfaceBorderStrong,
              width: AppTheme.hairline,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSize(
                duration: AppTheme.motionMedium,
                curve: AppTheme.interactiveCurve,
                alignment: Alignment.bottomCenter,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final dock in docks) ...[
                      dock,
                      Divider(
                        height: AppTheme.hairline,
                        thickness: AppTheme.hairline,
                        color: colors.surfaceBorderStrong,
                      ),
                    ],
                  ],
                ),
              ),
              AnimatedPadding(
                duration: AppTheme.motionMedium,
                curve: AppTheme.interactiveCurve,
                padding: floating
                    ? const EdgeInsets.all(_inset)
                    : EdgeInsets.fromLTRB(
                        AppTheme.space12,
                        _inset,
                        AppTheme.space12,
                        _inset + dockBottom,
                      ),
                child: tabs,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.data,
    required this.selected,
    required this.onTap,
  });

  final ShellNavItem data;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = selected ? colors.primary : colors.textSecondary;
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? data.selectedIcon : data.icon,
              size: AppTheme.icon22,
              color: color,
            ),
            const SizedBox(height: AppTheme.space2),
            Text(
              data.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: colors.uiSmall.copyWith(
                fontSize: AppTheme.font11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? colors.textPrimary : colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Replacement for the bottom nav bar on desktop and tablet landscape - a
/// rail down the left edge, since a surface this wide has room to spare down
/// the side instead.
///
/// The hamburger at the top collapses it to [kNavRailCollapsedWidth], where
/// the labels drop and only the icons remain - a wide window can afford 240pt
/// of chrome, a phone held sideways cannot, so there it stays collapsed and
/// the hamburger goes.
///
/// On a desktop the open sessions are listed under the destinations, the way
/// the terminal's own rail lists them under the same destinations: the two
/// are one strip, and the terminal is a place in it rather than a screen
/// stacked over it. A phone keeps the single dock row at the bottom.
///
/// A landscape cutout is inset the rail sits behind, not room taken out of
/// it: the rail grows by it and the `SafeArea` below hands its contents the
/// full width back, or a collapsed rail would be 64pt with a 48pt cutout
/// eaten out of it, leaving nothing for the icons to be drawn in. The width
/// change is animated by laying out the contents at the width being
/// animated to and clipping them, not by laying out at each intermediate
/// width - a 240pt label has no legible form at 100pt, so reflowing it frame
/// by frame would only produce an overflow stripe on its way out.
class _Sidebar extends StatelessWidget {
  const _Sidebar({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    required this.items,
    required this.collapsed,
    required this.dockSession,
    required this.dockSessionCount,
    required this.onDockTap,
    this.tunnels = const [],
    this.onTunnelsTap,
    this.sessions = const [],
    this.onSessionTap,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;
  final List<ShellNavItem> items;
  final bool collapsed;
  final ActiveSessionView? dockSession;
  final int dockSessionCount;
  final VoidCallback? onDockTap;

  /// The tunnels that are on, with the way to them where they get a row.
  final List<Tunnel> tunnels;
  final VoidCallback? onTunnelsTap;

  /// What the strip would hold: live tabs, and dropped ones it will pick
  /// back up. One detached on purpose is not a session on screen - it waits
  /// in the new-session sheet, as on a phone.
  final List<ActiveSessionView> sessions;
  final ValueChanged<ActiveSessionView>? onSessionTap;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final safeInset = MediaQuery.paddingOf(context).left;
    final width = navRailWidth(collapsed) + safeInset;
    final itemInset = collapsed ? AppTheme.space8 : AppTheme.space12;

    return AnimatedContainer(
      duration: navRailMotion,
      curve: AppTheme.interactiveCurve,
      width: width,
      decoration: BoxDecoration(
        color: context.colors.backgroundPrimary,
        border: Border(right: BorderSide(color: context.colors.surfaceBorder)),
      ),
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          minWidth: width,
          maxWidth: width,
          child: SafeArea(
            right: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.space12,
                    AppTheme.space12,
                    AppTheme.space12,
                    AppTheme.space4,
                  ),
                  child: Align(
                    alignment: collapsed
                        ? Alignment.center
                        : Alignment.centerLeft,
                    child: NavRailToggleButton(collapsed: collapsed),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      itemInset,
                      AppTheme.space4,
                      itemInset,
                      AppTheme.space12,
                    ),
                    children: [
                      for (int i = 0; i < items.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppTheme.space4,
                          ),
                          child: SidebarNavItem(
                            data: items[i],
                            selected: currentIndex == i,
                            collapsed: collapsed,
                            onTap: () => onSelected(i),
                          ),
                        ),
                      if (sessions.isNotEmpty && onSessionTap != null) ...[
                        Row(
                          children: [
                            Expanded(
                              child: SidebarSectionLabel(
                                t.nav.sessions,
                                collapsed: collapsed,
                              ),
                            ),
                            if (!collapsed)
                              StripActionButton(
                                tooltip: AppCommands.tooltip(
                                  t.terminal.selectDevice,
                                  AppCommand.newSession,
                                ),
                                icon: PhosphorIconsRegular.plus,
                                onTap: () => AppCommands.instance.run(
                                  AppCommand.newSession,
                                ),
                              ),
                          ],
                        ),
                        for (final session in sessions)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppTheme.space2,
                            ),
                            child: SidebarSessionRow(
                              session: session,
                              collapsed: collapsed,
                              onTap: () => onSessionTap!(session),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
                if (onTunnelsTap case final open?)
                  _TunnelDock(
                    tunnels: tunnels,
                    collapsed: collapsed,
                    onTap: open,
                  ),
                if (dockSession != null && onDockTap != null)
                  _SessionDock(
                    session: dockSession!,
                    sessionCount: dockSessionCount,
                    collapsed: collapsed,
                    onTap: onDockTap!,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The card asking to share anonymous stats, over the home screen just above
/// the navigation bar, while [AnalyticsService.asking] is up. It belongs to
/// the home screen only: [visible] is false on any other tab or behind the
/// terminal, and leaving home takes the question down for good.
class _AnalyticsAskOverlay extends StatelessWidget {
  const _AnalyticsAskOverlay({required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    final service = AnalyticsService.instance;
    return ValueListenableBuilder<bool>(
      valueListenable: service.asking,
      builder: (context, asking, _) {
        if (!asking || !visible) return const SizedBox.shrink();
        return Positioned(
          left: AppTheme.space12,
          right: AppTheme.space12,
          bottom: MediaQuery.paddingOf(context).bottom + AppTheme.space12,
          child: SafeArea(
            top: false,
            bottom: false,
            child: DesktopContentWidth(
              child: AnalyticsAskCard(
                onAnswer: (granted) => unawaited(service.setConsent(granted)),
              ),
            ),
          ),
        );
      },
    );
  }
}
