import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:window_manager/window_manager.dart';

import 'debug/debug_panel.dart';
import 'i18n/strings.g.dart';
import 'models/ssh_profile.dart';
import 'providers/account_provider.dart';
import 'providers/groups_provider.dart';
import 'providers/live_presence_provider.dart';
import 'providers/profiles_provider.dart';
import 'providers/snippets_provider.dart';
import 'providers/ssh_session_manager_provider.dart';
import 'providers/sync_provider.dart';
import 'providers/terminal_overlay_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/lock_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/analytics/analytics_service.dart';
import 'services/app/app_commands.dart';
import 'services/app/debug_interstitials.dart';
import 'services/app/legal_updates_service.dart';
import 'services/app/onboarding_service.dart';
import 'services/app/review_prompt_service.dart';
import 'services/app/tag_migration_service.dart';
import 'services/app/whats_new_service.dart';
import 'services/platform/desktop_window.dart';
import 'services/platform/local_notifications_service.dart';
import 'services/platform/quick_actions_service.dart';
import 'services/pro/pro_service.dart';
import 'services/push/push_service.dart';
import 'services/security/lock_service.dart';
import 'services/security/recents_cover.dart';
import 'services/security/relock_guard.dart';
import 'services/settings/toolbar_share_link.dart';
import 'services/ssh/ssh_link.dart';
import 'services/terminal/in_app_alerts.dart';
import 'services/terminal/terminal_alerts.dart';
import 'theme/theme.dart';
import 'utils/platform_info.dart';
import 'widgets/onboarding/legal_update_dialog.dart';
import 'widgets/onboarding/tag_migration_modal.dart';
import 'widgets/onboarding/whats_new_modal.dart';
import 'widgets/pro/pro_welcome_dialog.dart';
import 'widgets/profiles/profile_avatar.dart';
import 'widgets/profiles/profile_form_dialog.dart';
import 'widgets/terminal/terminal_scheme_theme.dart';
import 'widgets/terminal/toolbar_import_sheet.dart';
import 'widgets/ui/app_notifications.dart';
import 'widgets/window/desktop_status_bar.dart';
import 'widgets/window/desktop_tray_host.dart';
import 'widgets/window/title_bar.dart';

final navigatorKey = GlobalKey<NavigatorState>();

class SshClientApp extends StatelessWidget {
  const SshClientApp({super.key, this.home});

  /// What opens instead of the app itself - the share screen, which runs in
  /// an engine of its own with the same theme, strings and navigator.
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      retry: (_, _) => null,
      child: TranslationProvider(child: _AppRoot(home: home)),
    );
  }
}

class _AppRoot extends ConsumerWidget {
  const _AppRoot({this.home});

  final Widget? home;

  /// The share screen asks for the PIN itself and never outlives one share,
  /// so only the app proper can be locked again.
  ///
  /// [MaterialUiCompatibilityBridge] hands the theme down to the packages
  /// still built on the framework's own Material library - the dropdowns,
  /// the code editor, the web view - which would otherwise find no theme of
  /// theirs and draw in Material's defaults.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final wideLayout = isWideLayout(context);
    return MaterialApp(
      title: 'Termphin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.themeFor(AppColors.light, wideLayout: wideLayout),
      darkTheme: AppTheme.themeFor(AppColors.dark, wideLayout: wideLayout),
      themeMode: themeMode.themeMode,
      navigatorKey: navigatorKey,
      navigatorObservers: [AppCommands.instance.modalObserver],
      home: home ?? const _AppGate(),
      // ignore: deprecated_member_use
      builder: (context, child) => MaterialUiCompatibilityBridge(
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.systemOverlayStyleFor(context.colors),
          child: _ScaledMediaQuery(
            child: _DesktopChrome(
              child: debugPanelEnabled
                  ? DebugPanel(
                      navigatorKey: navigatorKey,
                      child: home == null
                          ? _RelockLayer(
                              child: child ?? const SizedBox.shrink(),
                            )
                          : child ?? const SizedBox.shrink(),
                    )
                  : home == null
                  ? _RelockLayer(child: child ?? const SizedBox.shrink())
                  : child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}

/// The lock screen [RelockGuard] puts back, over the navigator rather than
/// inside it, so no route, dialog or connection prompt can be drawn above it.
///
/// The app under it stays mounted - its sessions keep running and nothing
/// has to be rebuilt after the PIN - but off stage, without focus or tickers:
/// it neither paints nor takes a key. The lock screen sits in an overlay of
/// its own, beside the navigator rather than under it, since it has none to
/// borrow.
class _RelockLayer extends StatelessWidget {
  const _RelockLayer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final guard = RelockGuard.instance;
    return ListenableBuilder(
      listenable: guard,
      builder: (context, _) {
        final locked = guard.locked;
        return Stack(
          fit: StackFit.expand,
          children: [
            TickerMode(
              enabled: !locked,
              child: Offstage(
                offstage: locked,
                child: ExcludeFocus(excluding: locked, child: child),
              ),
            ),
            if (locked)
              Overlay.wrap(
                key: const ValueKey('relockOverlay'),
                child: LockScreen(onUnlocked: guard.unlocked),
              ),
          ],
        );
      },
    );
  }
}

/// On a desktop, the app's own title bar over everything the navigator shows -
/// pages, dialogs and sheets alike sit under it, as they would under the
/// system's - and, on Linux, the edges to resize the window by, which a
/// window without the system's frame has lost.
///
/// The bar is outside the navigator, so its menus and tooltips get an
/// overlay of their own to open in, and a transparent `Material` to draw
/// text on. In a session it is part of the session's chrome, painted in the
/// terminal's scheme like the rail beside it. Being the top of the window,
/// it leaves nothing below it a status bar or a cutout to keep clear of.
///
/// It wraps the relock layer rather than sitting under it, so the window
/// can still be moved, resized and closed while the lock screen is up.
class _DesktopChrome extends StatelessWidget {
  const _DesktopChrome({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!platformHas(PlatformFeature.customWindowChrome)) return child;
    BuildContext? navigatorContext() => navigatorKey.currentContext;
    Widget chrome = Overlay(
      initialEntries: [
        OverlayEntry(
          builder: (context) => Column(
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: terminalOnScreen,
                builder: (context, inSession, bar) =>
                    inSession ? TerminalSchemeTheme(child: bar!) : bar!,
                child: Material(
                  type: MaterialType.transparency,
                  child: DesktopTitleBar(navigatorContext: navigatorContext),
                ),
              ),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  removeBottom: true,
                  child: child,
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: terminalOnScreen,
                builder: (context, inSession, bar) =>
                    inSession ? TerminalSchemeTheme(child: bar!) : bar!,
                child: Material(
                  type: MaterialType.transparency,
                  child: DesktopStatusBar(navigatorContext: navigatorContext),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (isLinuxPlatform) {
      chrome = ValueListenableBuilder<bool>(
        valueListenable: DesktopWindow.instance.maximized,
        builder: (context, maximized, inner) => maximized
            ? inner!
            : DragToResizeArea(
                window: DesktopWindow.instance.window,
                resizeEdgeSize: 6,
                child: inner!,
              ),
        child: chrome,
      );
    }
    return DesktopTrayHost(
      navigatorContext: navigatorContext,
      child: AppMenuBar(navigatorContext: navigatorContext, child: chrome),
    );
  }
}

/// Bounds the system font scale for the whole app.
///
/// Android's font-size slider reaches 2.0, and Display size shrinks the
/// viewport on top of that. A terminal client is dense by nature - tab strip,
/// key toolbar and nav bar all compete for the same screen - and at the far
/// end of that range they stop fitting rather than merely looking large.
/// Clamping keeps every one of them legible without any of them collapsing,
/// and the place where big text actually matters, the terminal itself, has
/// its own font size in settings that this does not touch.
///
/// A desktop draws the interface one step smaller on top of that
/// ([AppTheme.desktopTextScale]); the terminal undoes it for itself.
class _ScaledMediaQuery extends StatelessWidget {
  const _ScaledMediaQuery({required this.child});

  static const _minScale = 0.85;
  static const _maxScale = 1.3;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final query = MediaQuery.of(context);
    final clamped = query.textScaler.clamp(
      minScaleFactor: _minScale,
      maxScaleFactor: _maxScale,
    );
    return MediaQuery(
      data: query.copyWith(
        textScaler: isDesktopPlatform
            ? TextScaler.linear(clamped.scale(1) * AppTheme.desktopTextScale)
            : clamped,
      ),
      child: child,
    );
  }
}

/// Checks onboarding and lock state on startup. Shows OnboardingScreen once,
/// then LockScreen if a PIN is set, otherwise goes straight to the app.
class _AppGate extends ConsumerStatefulWidget {
  const _AppGate();

  @override
  ConsumerState<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends ConsumerState<_AppGate> {
  final _appLinks = AppLinks();
  StreamSubscription<String>? _linkSub;
  String? _pendingLink;
  String? _lastLink;
  DateTime? _lastLinkTime;

  /// The session of a notification tapped before the app could show it: the
  /// gate had not been checked yet, or the PIN or onboarding was up.
  String? _pendingNotified;

  bool _needsOnboarding = false;
  bool _locked = false;
  bool _checked = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    startRecentsCover();
    final sync = ref.read(syncCoordinatorProvider);
    final presence = ref.read(livePresenceControllerProvider);
    _lifecycle = AppLifecycleListener(
      onInactive: () {
        if (isDesktopPlatform) RelockGuard.instance.windowLeft();
      },
      onResume: RelockGuard.instance.windowEntered,
      onHide: () {
        RelockGuard.instance.appHidden();
        presence.setForeground(false);
      },
      onShow: () {
        RelockGuard.instance.appShown();
        presence.setForeground(true);
        sync.resumed();
        unawaited(ProService.instance.resumed());
      },
    );
    ref.listenManual(accountProvider, (previous, user) {
      if (user == null) {
        if (previous != null) unawaited(ProService.instance.signedOut());
        unawaited(ProService.instance.refresh());
      } else if (previous?.uid != user.uid) {
        unawaited(ProService.instance.refresh());
      }
    }, fireImmediately: true);
    _initLinkHandling();
    LocalNotificationsService.instance.onOpenSession = (sessionId) {
      _noteOpened(
        relayTargetFromPayload(sessionId) != null ? 'push' : 'terminal',
      );
      _onNotificationTapped(sessionId);
    };
    PushService.instance.onOpenRelayed = (profileId, session) {
      _noteOpened('push');
      _onNotificationTapped('$kRelayPayloadPrefix$profileId:$session');
    };
    InAppAlerts.instance.present = _presentAlert;
    _checkGate();
  }

  void _initLinkHandling() {
    _linkSub = _appLinks.stringLinkStream.listen(_onLinkReceived);
    unawaited(_checkInitialLink());
  }

  /// Opens the link the app was launched with, if any. A missing platform
  /// channel or any other failure to read it just means there is no link.
  Future<void> _checkInitialLink() async {
    try {
      final initial = await _appLinks.getInitialLinkString();
      if (initial != null && mounted) {
        _onLinkReceived(initial);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    LocalNotificationsService.instance.onOpenSession = null;
    PushService.instance.onOpenRelayed = null;
    InAppAlerts.instance.present = null;
    _lifecycle.dispose();
    _linkSub?.cancel();
    _linkSub = null;
    super.dispose();
  }

  Future<void> _checkGate() async {
    final needsOnboarding =
        forceOnboarding || !await OnboardingService.instance.isCompleted();
    final enabled = await LockService.instance.isLockEnabled;
    if (!needsOnboarding && !enabled) await _openPendingNotified();
    if (!mounted) return;
    setState(() {
      _needsOnboarding = needsOnboarding;
      _locked = enabled;
      _checked = true;
    });
    if (!enabled) unawaited(RelockGuard.instance.arm());
    if (_ready) unawaited(_openPendingNotified());
    _flushPendingLinkIfReady();
  }

  /// A link that opened the app already says which machine to add, so it
  /// takes priority over the onboarding answer. Otherwise, someone who says
  /// they have a machine goes straight to the form rather than to an empty
  /// list with a button on it - filled in, if they typed it on the way.
  /// Machines brought in from `~/.ssh/config` are already in the list, which
  /// is then where to land.
  void _onOnboardingComplete(OnboardingResult result) {
    setState(() => _needsOnboarding = false);
    if (_ready) unawaited(_openPendingNotified());
    if (_pendingLink != null) {
      _flushPendingLinkIfReady();
      return;
    }
    if (result.target != null ||
        (result.answer == ServerAnswer.hasServer && result.imported == 0)) {
      _openFirstProfileForm(prefill: result.target);
    }
  }

  void _openFirstProfileForm({SshLink? prefill}) {
    final nav = navigatorKey.currentState;
    if (nav == null || _locked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _locked) return;
        _openFirstProfileForm(prefill: prefill);
      });
      return;
    }
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileFormDialog(prefill: prefill),
        fullscreenDialog: true,
      ),
    );
  }

  /// The session of a tapped notification is asked for before the app is
  /// built, so that is what the PIN opens on.
  Future<void> _onUnlocked() async {
    if (_pendingNotified != null && !_needsOnboarding) {
      await _openPendingNotified();
      if (!mounted) return;
    }
    setState(() => _locked = false);
    unawaited(RelockGuard.instance.arm());
    _flushPendingLinkIfReady();
  }

  /// Holds the link until the app is unlocked, to avoid leaking the machine
  /// address on the lock screen; if it locks again before that, the form it
  /// opens waits as the first thing on screen after the PIN.
  void _onLinkReceived(String linkStr) {
    final now = DateTime.now();
    if (_lastLink == linkStr &&
        _lastLinkTime != null &&
        now.difference(_lastLinkTime!) < const Duration(seconds: 1)) {
      return;
    }
    _lastLink = linkStr;
    _lastLinkTime = now;

    if (!_checked || _locked || _needsOnboarding) {
      _pendingLink = linkStr;
      return;
    }
    RelockGuard.instance.whenUnlocked(() {
      if (mounted) _openLink(linkStr);
    });
  }

  void _flushPendingLinkIfReady() {
    if (!_checked || _locked || _needsOnboarding) return;
    final link = _pendingLink;
    if (link == null) return;
    _pendingLink = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openLink(link);
    });
  }

  /// A shared toolbar only ever asks: nothing is added until the sheet has
  /// shown what its keys type and the user has said yes.
  void _openLink(String linkStr) {
    final nav = navigatorKey.currentState;
    final navContext = navigatorKey.currentContext;
    if (nav == null || navContext == null || !navContext.mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _openLink(linkStr);
      });
      return;
    }

    final t = Translations.of(navContext);
    if (isToolbarShareLink(linkStr)) {
      final share = parseToolbarShareLink(linkStr);
      if (share == null) {
        AppNotifications.error(navContext, t.toolbar.importInvalid);
      } else {
        unawaited(showToolbarImportSheet(navContext, share));
      }
      return;
    }

    final parsed = parseSshLink(linkStr);
    if (parsed == null) {
      AppNotifications.error(navContext, t.profileForm.linkInvalid);
      return;
    }

    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileFormDialog(prefill: parsed),
        fullscreenDialog: true,
      ),
    );
    AppNotifications.success(navContext, t.profileForm.linkPrefilled);
  }

  /// Whether the app itself is on screen, past the startup PIN and the
  /// onboarding.
  bool get _ready => _checked && !_locked && !_needsOnboarding;

  /// Records a tapped notification, by what it came through: [via] is
  /// `push` from a server, `terminal` from a session the app had open, or
  /// `in_app` for the card shown while the app was in front.
  void _noteOpened(String via) => unawaited(
    AnalyticsService.instance.capture(
      AnalyticsEvent.notificationOpened,
      properties: {AnalyticsProperty.via: via},
    ),
  );

  /// Shows [alert] as a card at the top of the app; opening it does what
  /// tapping the system notification would. Behind the PIN screen it is left
  /// to the system, which keeps it until the user is back in.
  bool _presentAlert(TerminalAlert alert) {
    if (!_ready || RelockGuard.instance.holding) return false;
    final context = navigatorKey.currentContext;
    if (context == null || !context.mounted) return false;
    AppNotifications.alert(
      context,
      title: alert.title,
      body: alert.body,
      actionLabel: t.notifications.openSession,
      onOpen: () {
        _noteOpened('in_app');
        unawaited(_openNotifiedSession(alert.sessionId, atOnce: false));
      },
    );
    return true;
  }

  /// Opens the session a tapped system notification was about, once the user
  /// is past the PIN: at startup that is this gate's own lock screen, later
  /// the one [RelockGuard] puts back.
  void _onNotificationTapped(String sessionId) {
    if (!_ready) {
      _pendingNotified = sessionId;
      return;
    }
    RelockGuard.instance.whenUnlocked(
      () => unawaited(_openNotifiedSession(sessionId)),
    );
  }

  /// Opens what [_pendingNotified] holds, and is done when it has been asked
  /// for - or, so that a list of machines that cannot be read never keeps the
  /// app from starting, after a moment without it.
  Future<void> _openPendingNotified() async {
    final sessionId = _pendingNotified;
    if (sessionId == null) return;
    _pendingNotified = null;
    await _openNotifiedSession(
      sessionId,
    ).timeout(const Duration(seconds: 2), onTimeout: () {});
  }

  /// Puts the session a notification was about in front: one of this device's
  /// own tabs, with the rest of them behind it, or for a push the machine's
  /// session it names. A session gone since does nothing. [atOnce] shows it
  /// without the terminal's entrance.
  Future<void> _openNotifiedSession(
    String sessionId, {
    bool atOnce = true,
  }) async {
    final relayed = relayTargetFromPayload(sessionId);
    if (relayed != null) {
      return _openRelayedSession(relayed.$1, relayed.$2, atOnce: atOnce);
    }
    final session = ref.read(sshSessionManagerProvider).getSession(sessionId);
    if (session == null) return;
    _uncoverShell();
    ref
        .read(terminalOverlayProvider.notifier)
        .show(sessionId, session.profile, atOnce: atOnce);
  }

  /// Opens what a push from a server names: that machine's session [session]
  /// - picked up from the server if this phone had not seen it - or, when
  /// the server named none, the machine as if tapped on the home screen.
  /// Waits for the saved machines to be read, which at launch they may not
  /// have been yet; a machine deleted since does nothing.
  Future<void> _openRelayedSession(
    String profileId,
    String session, {
    required bool atOnce,
  }) async {
    final SshProfile? profile;
    if (profileId == kLocalProfileId) {
      if (!platformHas(PlatformFeature.localSessions)) {
        final context = navigatorKey.currentContext;
        if (context == null || !context.mounted) return;
        AppNotifications.info(
          context,
          Translations.of(context).session.localUnavailableHere,
        );
        return;
      }
      profile = localComputerProfile(name: t.profiles.thisComputer);
    } else {
      await ref.read(profilesProvider.notifier).loaded;
      if (!mounted) return;
      profile = ref
          .read(profilesProvider)
          .where((profile) => profile.id == profileId)
          .firstOrNull;
    }
    if (profile == null) return;
    _uncoverShell();
    final overlay = ref.read(terminalOverlayProvider.notifier);
    if (session.isEmpty) {
      overlay.openProfile(profile, atOnce: atOnce);
      return;
    }
    final tabId = ref
        .read(sshSessionManagerProvider)
        .adoptRemoteSession(profile, session);
    overlay.show(tabId, profile, scope: SiblingScope.none, atOnce: atOnce);
  }

  /// Closes the pages lying over the shell, where the terminal would open out
  /// of sight beneath them. A dialog, a form and a page with something
  /// unsaved stay: closing those would answer or discard for the user.
  void _uncoverShell() => navigatorKey.currentState?.popUntil(
    (route) =>
        route.isFirst ||
        route is! PageRoute ||
        route.fullscreenDialog ||
        route.popDisposition == RoutePopDisposition.doNotPop,
  );

  @override
  Widget build(BuildContext context) {
    if (!_checked) {
      return Scaffold(
        backgroundColor: context.colors.backgroundPrimary,
        body: const SizedBox.shrink(),
      );
    }
    if (_needsOnboarding) {
      return OnboardingScreen(onComplete: _onOnboardingComplete);
    }
    if (_locked) {
      return LockScreen(onUnlocked: _onUnlocked);
    }
    return const _AppShell();
  }
}

/// Wraps the home screen. When active SSH sessions exist and user presses
/// back on the root screen, minimize the app instead of closing it.
class _AppShell extends ConsumerStatefulWidget {
  const _AppShell();

  @override
  ConsumerState<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<_AppShell> {
  @override
  void initState() {
    super.initState();
    final service = QuickActionsService.instance;
    service.isReady = () => navigatorKey.currentContext?.mounted ?? false;
    service.onOpenProfile = _openQuickActionProfile;
    service.iconIds = ProfileAvatarData.icons.map((icon) => icon.id).toList();
    service.normalizeColorHex = (hex) => ProfileAvatarColor.forHex(hex).hex;
    service.init();
    ProWelcome.host = () => navigatorKey.currentContext;
    ProService.instance.active.addListener(_welcomePro);
    final openedOnSession = ref.read(terminalOverlayProvider) != null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (openedOnSession) {
        ProWelcome.ready();
      } else {
        _runStartupInterstitials().whenComplete(ProWelcome.ready);
      }
    });
  }

  /// Pro just came on - bought, restored, redeemed or picked up from the
  /// web: welcome it, once the launch's own dialogs are done.
  void _welcomePro() => unawaited(ProWelcome.maybeShow());

  @override
  void dispose() {
    ProService.instance.active.removeListener(_welcomePro);
    ProWelcome.host = null;
    super.dispose();
  }

  /// What a quick-action shortcut does once it is allowed through: the same
  /// as tapping the machine on the home screen.
  void _openQuickActionProfile(SshProfile profile) {
    final context = navigatorKey.currentContext;
    if (context == null || !context.mounted) return;

    ProviderScope.containerOf(
      context,
    ).read(terminalOverlayProvider.notifier).openProfile(profile);
  }

  /// What the home screen may interrupt with, in order: a material change
  /// to the terms or the privacy policy, what changed in the app, then the
  /// one question this release has to ask, then - only if none of those
  /// spoke - the one-time question about sharing anonymous stats, and only
  /// if that did not come up either, the store prompt. None of it when a
  /// tapped notification started the app: the user came for that session, and
  /// everything here is still pending at the next launch.
  ///
  /// The review dialog never stacks on another modal: two interstitials get
  /// both dismissed unread. The tag conversion is not subject to that budget,
  /// because it is a question about the user's own data rather than an
  /// announcement, and skipping it would leave the data half-migrated.
  ///
  /// It runs here rather than in `_AppGate` so it lands after what's new. That
  /// means the home screen has already read the group list by the time it is
  /// answered, which is why `TagMigrationService.apply` sets that list rather
  /// than adding to it.
  Future<void> _runStartupInterstitials() async {
    final packageInfo = await PackageInfo.fromPlatform();

    var interrupted = false;
    final legal = await LegalUpdatesService.instance.pending();
    if (legal != null && mounted) {
      await showLegalUpdateDialog(context, legal);
      await LegalUpdatesService.instance.markSeen();
      interrupted = true;
    }

    final highlights = await WhatsNewService.instance.pendingSince(
      packageInfo.version,
    );
    if (!mounted) return;
    if (highlights.isNotEmpty) {
      await showWhatsNewModal(context, highlights);
      await WhatsNewService.instance.markSeen(highlights);
      interrupted = true;
    }

    final migration = TagMigrationService();
    if (await migration.isPending()) {
      final plan = await migration.detect();
      if (!mounted) return;
      if (!plan.isEmpty) {
        await showTagMigrationModal(context, plan, service: migration);
        if (!mounted) return;
        await ref.read(profileGroupsProvider.notifier).loadGroups();
        await ref.read(profilesProvider.notifier).loadProfiles();
        await ref.read(snippetsProvider.notifier).loadSnippets();
        interrupted = true;
      }
    }

    if (interrupted) return;
    if (await AnalyticsService.instance.maybeAsk()) return;
    if (await ReviewPromptService.instance.maybePrompt(packageInfo.version)) {
      unawaited(
        AnalyticsService.instance.capture(AnalyticsEvent.reviewPromptRequested),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profiles = ref.watch(profilesProvider);
    QuickActionsService.instance.update(profiles);
    return const MainShell();
  }
}
