import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../i18n/strings.g.dart';
import '../../models/active_session.dart';
import '../../models/agent_feature.dart';
import '../../models/remote_agent_status.dart';
import '../../models/remote_shell.dart';
import '../../models/session_control.dart';
import '../../models/session_tab.dart';
import '../../models/ssh_key.dart';
import '../../models/ssh_profile.dart';
import '../../utils/display_host.dart';
import '../../utils/platform_info.dart';
import '../realtime/presence_device.dart';
import '../realtime/presence_state.dart';
import '../settings/setting.dart';
import '../settings/terminal_settings.dart';
import '../sftp/cancel_token.dart';
import '../storage/profile_storage.dart';
import '../storage/ssh_key_storage.dart';
import '../terminal/agent_probe_cache.dart';
import '../terminal/front_program.dart';
import '../terminal/local_agent_service.dart';
import '../terminal/local_agent_transport.dart';
import '../terminal/osc_markers.dart';
import '../terminal/remote_mux_commands.dart';
import '../terminal/session_transport.dart';
import '../terminal/terminal_notification.dart';
import '../terminal/win32_input.dart';
import 'authorized_keys.dart';
import 'remote_agent_service.dart';
import 'ssh_prompts.dart';
import 'ssh_service.dart';
import 'trusted_once.dart';
import 'typed_passwords.dart';

/// When false, new tabs connect with a plain SSH shell and never probe or
/// install the Termphin helper (no persistence across disconnects).
const kRemoteAgentEnabledPrefsKey = 'remote_agent_enabled';

/// Whether the user asked for the helper.
final Setting<bool> remoteAgentSetting = Setting.boolean(
  kRemoteAgentEnabledPrefsKey,
  fallback: true,
);

/// Two tabs sharing the screen, first of the two on top or on the left, and
/// the share of the room the first one gets.
/// One saved split step: [first]'s pane split off from [second]'s, [first]
/// keeping [ratio] of the room. [axis] is the split's direction where the
/// layout fixes one - a desktop's - and null where the screen decides, as on
/// a phone. A group of more than two panes is several, played back in order.
typedef SavedSplit = ({
  String first,
  String second,
  double ratio,
  String? axis,
});

/// Owns SSH transports and persistent-session bookkeeping in Dart.
///
/// Keeping this layer platform-neutral lets the same terminal and SSH stack run
/// on Android and iOS. Remote shell persistence remains provided by the
/// Termphin helper on the server.
class SshSessionManager extends ChangeNotifier {
  SshSessionManager._({
    RemoteAgentService? remoteAgentService,
    SshService Function()? serviceFactory,
    LocalAgentService? localAgentService,
    LocalAgentTransport Function()? localTransportFactory,
  }) : _remoteAgentService = remoteAgentService ?? const RemoteAgentService(),
       _serviceFactory = serviceFactory ?? SshService.new,
       _localAgentService = localAgentService ?? LocalAgentService(),
       _localTransportFactory =
           localTransportFactory ?? LocalAgentTransport.new;

  @visibleForTesting
  SshSessionManager.test({
    RemoteAgentService? remoteAgentService,
    SshService Function()? serviceFactory,
    LocalAgentService? localAgentService,
    LocalAgentTransport Function()? localTransportFactory,
  }) : _remoteAgentService = remoteAgentService ?? const RemoteAgentService(),
       _serviceFactory = serviceFactory ?? SshService.new,
       _localAgentService = localAgentService ?? LocalAgentService(),
       _localTransportFactory =
           localTransportFactory ?? LocalAgentTransport.new;

  static final instance = SshSessionManager._();
  static const _uuid = Uuid();
  static const _sessionOrderKey = 'active_session_order';
  static const _lastActiveSessionKey = 'last_active_session_id';
  static const _sessionTabsKey = 'session_tabs';
  static const _sessionSplitsKey = 'session_splits';
  static const _agentStatusPrefix = 'remote_agent_status_';

  final RemoteAgentService _remoteAgentService;
  late final RemoteMuxCommands _mux = RemoteMuxCommands(_remoteAgentService);
  final SshService Function() _serviceFactory;
  final LocalAgentService _localAgentService;

  /// The local sessions as the agent on this computer last listed them,
  /// with what each is doing; null before the first listing.
  ValueListenable<List<PresenceSession>?> get localPresence =>
      _localAgentService.presence;
  final LocalAgentTransport Function() _localTransportFactory;
  final Map<String, ActiveSessionView> _sessions = {};
  final List<String> _sessionOrder = [];
  final List<SavedSplit> _splits = [];
  final Map<String, SessionTab> _tabs = {};

  /// The login passwords typed for each open tab; see [TypedPasswords].
  final Map<String, TypedPasswords> _typedPasswords = {};

  final Map<String, Set<String>> _unfinishedUploads = {};

  final _trustedOnce = TrustedOnce();

  /// Half-written files a lost connection left on [sessionId]'s machine: they
  /// could not be removed then, and are as soon as it answers again. Kept
  /// here because a reconnect may put another session object behind the tab.
  Set<String> unfinishedUploads(String sessionId) =>
      _unfinishedUploads.putIfAbsent(sessionId, () => {});
  final Map<String, RemoteAgentStatus> _agentStatuses = {};
  final AgentProbeCache _agentProbes = AgentProbeCache();
  final List<void Function(String runId, int exitCode)> _snippetRunListeners =
      [];

  bool _initialized = false;
  String? _lastActiveSessionId;

  /// How a connection asks the user about an unrecognised host key, and how
  /// it puts a keyboard-interactive round (2FA, PAM) in front of them.
  ///
  /// Installed from `main.dart` rather than imported here, for the same
  /// reason the foreground service is: both answers are drawn by Flutter, and
  /// this layer stays platform-neutral. Left null - in tests, and in any path
  /// that runs before the UI exists - an unknown host key is refused rather
  /// than waved through.
  HostKeyPrompt? hostKeyPrompt;
  KeyboardInteractivePrompt? keyboardInteractivePrompt;

  Map<String, ActiveSessionView> get sessions => Map.unmodifiable(_sessions);

  int get activeCount => _sessions.values
      .where((session) => !session.dropped && !session.isRun)
      .length;

  ActiveSessionView? getSession(String sessionId) => _sessions[sessionId];

  bool hasSession(String sessionId) => _sessions.containsKey(sessionId);

  List<ActiveSessionView> get activeSessions =>
      _ordered((session) => !session.dropped && !session.isRun);

  List<ActiveSessionView> get tabs => _ordered((session) => !session.isRun);

  List<ActiveSessionView> get snippetRunSessions =>
      _ordered((session) => session.isRun);

  /// Whether [session] belongs in the tab strip that opening a session
  /// restores around it.
  ///
  /// A tab still attached from earlier this run qualifies; so does one that
  /// was attached right up until the process died, since it is about to be
  /// picked back up. Anything the user detached on purpose does not - that
  /// lives in the new-session sheet, which is where it gets picked up from.
  ///
  /// A plain SSH tab (no termphin-agent) has nothing server-side to resume -
  /// reconnecting just opens a fresh shell, which succeeds unconditionally
  /// whether or not this is actually wanted, so it would never fail its way
  /// into being forgotten and would instead keep silently reviving itself
  /// every launch. A persistent (multiplexed) tab can at least be verified
  /// against something real on the far end, so only that kind is worth
  /// auto-reconnecting sight unseen; a dropped plain-SSH sibling waits to be
  /// picked deliberately.
  bool restorableSession(ActiveSessionView session) {
    if (!session.dropped) return true;
    if (!wasConnectedTab(session.id)) return false;
    return session.multiplexer.isPersistent;
  }

  /// Every tab a restore would pull in, across every profile.
  List<ActiveSessionView> get restorableTabs =>
      tabs.where(restorableSession).toList();

  /// How many tabs the strip ends up holding when [sessionId] is opened with
  /// every restorable sibling pulled in alongside it.
  ///
  /// This is what the session dock's badge has to promise: counting all tabs
  /// instead over-reports by however many the user detached on purpose, which
  /// are restored by nothing and so never reach the strip.
  ///
  /// The session being opened always makes the strip, restorable or not - it
  /// is the one that was asked for.
  int restoreStripSize(String sessionId) {
    final restorable = restorableTabs;
    if (restorable.any((session) => session.id == sessionId)) {
      return restorable.length;
    }
    return restorable.length + 1;
  }

  List<ActiveSessionView> _ordered(bool Function(ActiveSessionView) test) {
    final remaining = <String, ActiveSessionView>{
      for (final session in _sessions.values)
        if (test(session)) session.id: session,
    };
    final ordered = <ActiveSessionView>[];
    for (final id in _sessionOrder) {
      final session = remaining.remove(id);
      if (session != null) ordered.add(session);
    }
    final missing = remaining.values.toList()
      ..sort((a, b) => a.connectedAt.compareTo(b.connectedAt));
    return [...ordered, ...missing];
  }

  String? resumableTabIdForProfile(String profileId) =>
      resumableTabForProfile(profileId)?.tabId;

  SessionTab? resumableTabForProfile(String profileId) {
    final candidates = resumableTabsForProfile(profileId)
      ..sort((a, b) {
        if (a.detached != b.detached) return a.detached ? 1 : -1;
        return b.lastSeen.compareTo(a.lastSeen);
      });
    return candidates.isEmpty ? null : candidates.first;
  }

  /// Every tab of [profileId] whose remote session is still on the server but
  /// has no live transport here - the tab bar only carries connected sessions,
  /// so this is what the new-session sheet offers to pick back up.
  List<SessionTab> resumableTabsForProfile(String profileId) =>
      _tabs.values.where((tab) {
        if (tab.profileId != profileId || tab.isRun) return false;
        if (!tab.multiplexer.isPersistent) return false;
        final live = _sessions[tab.tabId];
        return live == null || live.dropped;
      }).toList()..sort((a, b) => b.lastSeen.compareTo(a.lastSeen));

  String? muxNameFor(String tabId) => _tabs[tabId]?.muxName;

  /// Whether [tabId] was actually attached the last time the app ran, per
  /// what got persisted to disk - the only signal available for a tab this
  /// process hasn't touched yet (a cold-start stub always starts `dropped`,
  /// live or not, so opening the app never auto-connects on its own).
  ///
  /// A tab with no persisted record was never connected, and a tab the user
  /// detached on purpose never counts, however it went: the tab bar carries
  /// connected sessions only, and detaching is exactly the gesture for taking
  /// one out of it.
  bool wasConnectedTab(String tabId) {
    final tab = _tabs[tabId];
    if (tab == null) return false;
    return tab.wasConnected && !tab.detached;
  }

  /// Whether the tab strip should still be holding [tabId].
  ///
  /// False once it has been detached - deliberately parked on the server, to
  /// be picked back up from the new-session sheet - or ended outright. A tab
  /// that merely lost its connection stays true: reconnecting it is what the
  /// strip is for, which is why [restorableSession] is the wrong question
  /// here. That one asks what a *new* strip should be rebuilt from, and
  /// answers no for a dropped plain-SSH tab that the open strip must keep.
  ///
  /// A live, undropped session object wins outright: [startSession] notifies
  /// right after creating it, well before the handshake finishes and clears
  /// `detached` on the tab record, so trusting the tab record first would
  /// prune a tab that is mid-reattach. `dropped` is what [stopSession] sets
  /// on the very session it just detached, so that one still has to fall
  /// through to the tab record below.
  bool stripHoldsTab(String tabId) {
    final session = _sessions[tabId];
    if (session != null && !session.dropped) return true;
    final tab = _tabs[tabId];
    if (tab != null) return !tab.detached;
    return false;
  }

  /// Whether [tabId] has a tab record, which it only gets once a handshake
  /// has finished. [startSession] registers the session object optimistically
  /// and notifies before connecting, so a session alone says nothing about
  /// whether the connection ever happened.
  bool tabIsEstablished(String tabId) => _tabs.containsKey(tabId);

  RemoteAgentStatus? agentStatusFor(String profileId) =>
      _agentStatuses[profileId];

  ActiveSessionView? get lastActiveSession {
    final id = _lastActiveSessionId;
    if (id != null) {
      final session = _sessions[id];
      if (session != null && !session.dropped) return session;
    }
    final active = activeSessions;
    return active.isEmpty ? null : active.last;
  }

  ActiveSessionView? get lastSession {
    final id = _lastActiveSessionId;
    if (id != null) {
      final session = _sessions[id];
      if (session != null) return session;
    }
    return lastActiveSession;
  }

  List<ActiveSessionView> getSessionsForProfile(String profileId) => _sessions
      .values
      .where(
        (session) =>
            session.profile.id == profileId &&
            !session.dropped &&
            !session.isRun,
      )
      .toList();

  List<ActiveSessionView> allTabsForProfile(String profileId) {
    final live =
        _sessions.values
            .where(
              (session) =>
                  session.profile.id == profileId &&
                  !session.dropped &&
                  !session.isRun,
            )
            .toList()
          ..sort((a, b) => a.connectedAt.compareTo(b.connectedAt));
    final offline =
        _sessions.values
            .where(
              (session) =>
                  session.profile.id == profileId &&
                  session.dropped &&
                  !session.isRun,
            )
            .toList()
          ..sort((a, b) => b.connectedAt.compareTo(a.connectedAt));
    return [...live, ...offline];
  }

  /// What the end of a tab's shell means: [ended] when it ended on the
  /// server (see [shellEndedOnServer]), so the tab closes the way any
  /// terminal's does after `exit`; otherwise the link went and the tab is
  /// only dropped, for a reconnect to pick up. A session still connecting,
  /// or a snippet run whose output is still to be read, is only dropped.
  void _shellClosed(String sessionId, {required bool ended}) {
    final session = _sessions[sessionId];
    if (!ended ||
        session == null ||
        session.dropped ||
        session.connecting ||
        session.isRun) {
      markSessionDropped(sessionId);
      return;
    }
    _endedOnServer.add(session);
    _tabs.remove(sessionId);
    unawaited(_closeTab(sessionId, preserveOrder: false, forget: true));
  }

  /// Asks the server, or this computer, whether [session] is still there,
  /// after a local attach client or one on Windows failed. The client fails
  /// when the agent crashed or let this device go, and then the session runs
  /// on. It also fails when another device ended the session, which a
  /// reconnect would start anew.
  Future<void> _askWhetherEnded(ActiveSessionView session) async {
    var ended = false;
    try {
      final List<RemoteMuxSession> sessions;
      final bool usable;
      if (session.profile.isLocal) {
        sessions = await _localAgentService.list();
        usable = true;
      } else {
        final listed = await _withClient(
          session.profile,
          idempotent: true,
          _mux.list,
        );
        sessions = listed.sessions;
        usable = listed.agent.usable;
      }
      ended =
          usable && !sessions.any((remote) => remote.name == session.muxName);
    } catch (_) {
      ended = false;
    }
    if (!identical(_sessions[session.id], session)) return;
    _shellClosed(session.id, ended: ended);
  }

  final _endedOnServer = StreamController<ActiveSessionView>.broadcast(
    sync: true,
  );

  /// Each session whose shell ended on the server, `exit` typed here or
  /// anything done elsewhere, just before its tab goes.
  Stream<ActiveSessionView> get endedOnServer => _endedOnServer.stream;

  void markSessionDropped(String sessionId) {
    final session = _sessions[sessionId];
    if (session != null && !session.dropped) {
      session
        ..dropped = true
        ..connecting = false;
      final tab = _tabs[sessionId];
      if (tab != null && tab.wasConnected) {
        _tabs[sessionId] = tab.copyWith(wasConnected: false);
        unawaited(_saveSessionUiState());
      }
      notifyListeners();
    }
  }

  /// Whether the app is on screen. Sessions are pinged more often while it
  /// is, so a stall shows up while someone is there to see it.
  bool _foreground = true;

  bool get foreground => _foreground;

  /// The tab last brought to the front.
  String? get activeSessionId => _lastActiveSessionId;

  /// Whether the terminal is what is on screen rather than the machine list
  /// or settings - with [activeSessionId], which session its user is looking
  /// at. Kept by `MainShell`. A change is announced to listeners, so what
  /// remembers which session was last looked at sees the user leave the
  /// terminal for the machine list too.
  /// The panes of the tab in front on screen beside [activeSessionId] - its
  /// whole split, or the zoomed one alone. Kept by the terminal screen.
  Set<String> _panesOnScreen = const {};
  set panesOnScreen(Set<String> value) {
    if (setEquals(value, _panesOnScreen)) return;
    _panesOnScreen = value;
    notifyListeners();
  }

  /// The sessions whose output is on screen: none away from the terminal,
  /// otherwise the tab in front and every pane beside it in a split.
  Set<String> get sessionsOnScreen {
    final active = activeSessionId;
    if (!_terminalOnScreen || active == null) return const {};
    return _panesOnScreen.contains(active) ? _panesOnScreen : {active};
  }

  bool get terminalOnScreen => _terminalOnScreen;
  bool _terminalOnScreen = false;
  set terminalOnScreen(bool value) {
    if (value == _terminalOnScreen) return;
    _terminalOnScreen = value;
    _clearSeen();
    notifyListeners();
  }

  /// Sessions that notified since they were last looked at, for the dot on
  /// their tab and on the session dock. Only a session that exists gets
  /// one - a server's push names a machine, not a tab - and the one on
  /// screen never does: whoever is looking at it saw what happened.
  final _unread = <String>{};

  bool hasUnreadNotice(String sessionId) => _unread.contains(sessionId);

  bool get hasAnyUnreadNotice => _unread.any(_sessions.containsKey);

  void noteUnread(String sessionId) {
    if (!_sessions.containsKey(sessionId)) return;
    if (sessionId == _visibleSessionId) return;
    if (_unread.add(sessionId)) notifyListeners();
  }

  String? get _visibleSessionId =>
      _foreground && _terminalOnScreen ? _lastActiveSessionId : null;

  /// Forgets the dot of the session now on screen. True when there was one.
  bool _clearSeen() {
    final visible = _visibleSessionId;
    return visible != null && _unread.remove(visible);
  }

  /// Takes what programs in any session ask the terminal to announce. Set by
  /// `main`, which decides what of it reaches the system.
  void Function(ActiveSessionView session, TerminalNotification notification)?
  onTerminalNotification;

  final _notificationWatches =
      Expando<StreamSubscription<TerminalNotification>>();

  /// Hands [session]'s notifications to [onTerminalNotification], once per
  /// session object - a resumed session is the same object and keeps its
  /// subscription.
  void _watchNotifications(ActiveSessionView session) {
    if (_notificationWatches[session] != null) return;
    _notificationWatches[session] = session.notifications.listen(
      (notification) => onTerminalNotification?.call(session, notification),
    );
  }

  /// What the app types to tell an agent master the phone went to the
  /// background. The master's attach client takes it out of the input, so
  /// the shell never sees it - which is why only a master that knows it,
  /// [AgentFeature.backgroundNotices], is ever sent it.
  static final presenceAway = Uint8List.fromList(
    utf8.encode('\x1b]5386;away\x07'),
  );

  /// What the app types to tell the master the phone is back.
  static final presenceBack = Uint8List.fromList(
    utf8.encode('\x1b]5386;back\x07'),
  );

  /// What the app types to take control of a session another device
  /// holds. The master's attach client takes it out of the input.
  static final takeControlKeys = Uint8List.fromList(
    utf8.encode('\x1b]5386;control;take\x07'),
  );

  /// Takes [sessionId] from the device holding it: the master moves the
  /// session to this device's size and says so in its next control marker.
  /// Nothing for a session whose master does not hand control around.
  ///
  /// A master that takes device commands is asked with `take` over a
  /// connection of its own; an older one, never on Windows, with the keys.
  void takeControl(String sessionId) {
    final session = _sessions[sessionId];
    final transport = session?.transport;
    if (session == null || transport == null || session.dropped) return;
    if (session.control.value == null) return;
    if (_canUseDeviceCommands(session)) {
      unawaited(_runDeviceCommand(session, 'take'));
      return;
    }
    transport.write(takeControlKeys);
  }

  bool _canUseDeviceCommands(ActiveSessionView session) {
    final name = session.muxName;
    final deviceId = deviceDescription?.split(';').first;
    if (name == null || deviceId == null) return false;
    if (session.profile.isLocal) return true;
    return session.agentBinary != null &&
        RemoteMuxCommands.agentTakesDeviceCommands(session.masterVersion);
  }

  Future<void> _runDeviceCommand(ActiveSessionView session, String verb) async {
    final name = session.muxName;
    final deviceId = deviceDescription?.split(';').first;
    if (name == null || deviceId == null) return;
    if (session.profile.isLocal) {
      try {
        await _localAgentService.deviceCommand(verb, name, deviceId);
      } catch (_) {}
      return;
    }
    final binary = session.agentBinary;
    final client = session.sshService?.client;
    if (binary == null || client == null || client.isClosed) return;
    try {
      await client.run(
        RemoteMuxCommands.deviceCommand(binary, verb, name, deviceId),
      );
    } catch (_) {}
  }

  /// Which device this is, `<install id>;<kind>;<base64url name>`, set by
  /// the composition root. Null until it is known, and then nothing is
  /// said about the device.
  String? deviceDescription;

  /// [deviceDescription] as the keys typed to a master that does not take
  /// it on the command line.
  Uint8List? get deviceAnnouncement => switch (deviceDescription) {
    final description? => presenceDeviceAnnouncement(description),
    null => null,
  };

  /// Tells [session]'s master which device is attached, once per attach -
  /// the master names its version at the start of every one. Only a master
  /// that knows the message, [AgentFeature.deviceInfo], is ever sent it: an
  /// older one would pass it to the shell.
  void _announceDevice(ActiveSessionView session) {
    final announcement = deviceAnnouncement;
    final transport = session.transport;
    if (announcement == null ||
        transport == null ||
        session.multiplexer != Multiplexer.termphin ||
        AgentFeature.missingFor(
          session.masterVersion,
        ).contains(AgentFeature.deviceInfo)) {
      return;
    }
    transport.write(announcement);
  }

  /// How long notifications stay held after coming back if the marker never
  /// arrives - a master that went down meanwhile sends none.
  static const presenceMarkerWait = Duration(seconds: 10);

  /// Whether [session]'s master can be told the phone went away.
  static bool _hearsPresence(ActiveSessionView session) =>
      !session.dropped &&
      session.transport != null &&
      session.multiplexer == Multiplexer.termphin &&
      !AgentFeature.missingFor(
        session.masterVersion,
      ).contains(AgentFeature.backgroundNotices);

  /// Tells every master that can hear it that the phone went to the
  /// background. A phone that freezes the app - an iPhone - keeps its
  /// connection open, so without this the master would go on treating it as
  /// attached and never relay a notification. Notifications from these
  /// sessions are held from now until [comeBack]'s marker.
  void goAway() {
    for (final session in _sessions.values) {
      if (!_hearsPresence(session)) continue;
      session.away = true;
      session.holdingNotices = true;
      _tellPresence(session, away: true);
    }
  }

  /// Away or back by a device command where the master takes one - the
  /// only way a Windows master hears it - and by the keys otherwise.
  void _tellPresence(ActiveSessionView session, {required bool away}) {
    final verb = away ? 'away' : 'back';
    if (session.agentBinary?.isWindows ?? false) {
      if (_canUseDeviceCommands(session)) {
        unawaited(_runDeviceCommand(session, verb));
      }
      return;
    }
    session.transport!.write(away ? presenceAway : presenceBack);
  }

  /// Tells the masters told [goAway] that the phone is back. Notifications
  /// stay held until each master's marker, which follows whatever it queued
  /// meanwhile - the session's terminal sees it in order with the output -
  /// or [presenceMarkerWait] at the most.
  void comeBack() {
    for (final session in _sessions.values) {
      if (!session.away) continue;
      session.away = false;
      if (_hearsPresence(session)) _tellPresence(session, away: false);
      Timer(presenceMarkerWait, () => session.holdingNotices = false);
    }
  }

  void setForeground(bool foreground) {
    if (foreground == _foreground) return;
    _foreground = foreground;
    if (!foreground) _timesLeft++;
    for (final session in _sessions.values) {
      session.sshService?.setForeground(foreground);
    }
    if (foreground) _returned.add(null);
    if (_clearSeen()) notifyListeners();
  }

  int _timesLeft = 0;

  /// How many times the app has gone off screen. An attempt to connect that
  /// saw a smaller number than now has lived through a stay in the
  /// background.
  int get timesLeft => _timesLeft;

  final _returned = StreamController<void>.broadcast();

  /// Fires when the app comes back on screen. A retry counting down across
  /// the stay in the background was counting against a frozen process, not a
  /// failing server, so it has nothing left to wait for.
  Stream<void> get onReturned => _returned.stream;

  /// Marks sessions whose transport died while the app was away.
  ///
  /// Android freezes the process in the background, so [SshService]'s
  /// keepalive timer cannot be trusted to have already noticed the drop -
  /// without this a resumed tab looks connected for up to one health-check
  /// window and eats whatever the user types. A connect still in flight has
  /// no client yet, which is not the same as a dead one - a home screen
  /// shortcut opens its session just before the activity resumes, and
  /// dropping it here would cost a reconnect on every launch.
  void dropDeadSessions() {
    for (final session in _sessions.values.toList()) {
      final transport = session.transport;
      if (!session.dropped &&
          !session.connecting &&
          transport != null &&
          !transport.isAlive) {
        markSessionDropped(session.id);
      }
    }
  }

  /// Asks every session the server keeps alive whether its link still
  /// answers, after a network handover or a thaw from the background - the
  /// moments a socket dies without erroring. Only those sessions: a wrong
  /// call on one costs a reconnect, on any other the shell.
  ///
  /// Both wait only a few round trips; see [SshService.probeConnection]. A
  /// thaw once waited the full timeout in case the radio was still waking,
  /// but a link that died while frozen is the usual case there, and every
  /// second of that wait came before the reconnect even started - longer
  /// than quitting and reopening the app. A wrong call costs a resume, which
  /// waits on the same radio anyway.
  void probeSessions() {
    for (final session in _sessions.values) {
      if (session.dropped || !session.multiplexer.isPersistent) continue;
      session.sshService?.probeConnection(quick: true);
    }
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await _loadSessionUiState();
    await _restoreOfflineTabs();
    _reconcileSessionOrder();
    unawaited(_saveSessionUiState());
  }

  /// The splits the strip last left, for a restore to put back.
  List<SavedSplit> get savedSplits => [
    for (final split in _splits)
      if (_sessions.containsKey(split.first) &&
          _sessions.containsKey(split.second))
        split,
  ];

  /// Replaces what is saved about [ids] with [splits]. A strip holding only
  /// some of the tabs rewrites only those, and leaves the rest alone.
  void saveSplits(Iterable<String> ids, List<SavedSplit> splits) {
    final touched = ids.toSet();
    _splits
      ..removeWhere(
        (split) =>
            touched.contains(split.first) || touched.contains(split.second),
      )
      ..addAll(splits);
    unawaited(_saveSessionUiState());
  }

  Future<void> _loadSessionUiState() async {
    final preferences = await SharedPreferences.getInstance();
    final seen = <String>{};
    _sessionOrder
      ..clear()
      ..addAll(
        (preferences.getStringList(_sessionOrderKey) ?? const []).where(
          seen.add,
        ),
      );
    _lastActiveSessionId = preferences.getString(_lastActiveSessionKey);

    _splits.clear();
    for (final raw
        in preferences.getStringList(_sessionSplitsKey) ?? const <String>[]) {
      try {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        _splits.add((
          first: json['first'] as String,
          second: json['second'] as String,
          ratio: (json['ratio'] as num).toDouble(),
          axis: json['axis'] as String?,
        ));
      } catch (error) {
        debugPrint('[SshSessionManager] Invalid split record: $error');
      }
    }

    _tabs.clear();
    for (final raw
        in preferences.getStringList(_sessionTabsKey) ?? const <String>[]) {
      try {
        final tab = SessionTab.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        _tabs[tab.tabId] = tab;
      } catch (error) {
        debugPrint('[SshSessionManager] Invalid tab record: $error');
      }
    }

    _agentStatuses.clear();
    _agentProbes.clear();
    for (final key in preferences.getKeys().where(
      (key) => key.startsWith(_agentStatusPrefix),
    )) {
      final raw = preferences.getString(key);
      if (raw == null) continue;
      try {
        _agentStatuses[key.substring(_agentStatusPrefix.length)] =
            RemoteAgentStatus.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (error) {
        debugPrint('[SshSessionManager] Invalid agent status: $error');
      }
    }
  }

  Future<void> _saveSessionUiState() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_sessionOrderKey, _sessionOrder);
    await preferences.setStringList(_sessionSplitsKey, [
      for (final split in _splits)
        jsonEncode({
          'first': split.first,
          'second': split.second,
          'ratio': split.ratio,
          'axis': ?split.axis,
        }),
    ]);
    final lastActive = _lastActiveSessionId;
    if (lastActive == null) {
      await preferences.remove(_lastActiveSessionKey);
    } else {
      await preferences.setString(_lastActiveSessionKey, lastActive);
    }
    await _saveTabs(preferences);
  }

  Future<void> _saveTabs([SharedPreferences? preferences]) async {
    final prefs = preferences ?? await SharedPreferences.getInstance();
    await prefs.setStringList(
      _sessionTabsKey,
      _tabs.values.map((tab) => jsonEncode(tab.toJson())).toList(),
    );
  }

  /// Rebuilds a dropped [ActiveSessionView] stub for every surviving tab, so
  /// a cold start can show it before anything reconnects.
  ///
  /// Detached tabs still count: [allTabsForProfile] reads [_sessions], not
  /// [_tabs], so skipping them here made an explicitly-detached session
  /// disappear from its profile's tab list, leaving only whichever one
  /// [resumableTabForProfile] happened to pick. A run's session was never
  /// persistent, so there is nothing left of it to restore beyond what it
  /// already recorded.
  Future<void> _restoreOfflineTabs() async {
    if (_tabs.isEmpty) return;
    final profiles = await ProfileStorage().loadProfiles();
    final profilesById = {for (final profile in profiles) profile.id: profile};
    var changed = false;
    for (final tab in _tabs.values.toList()) {
      final profile = tab.profileId == kLocalProfileId
          ? (platformHas(PlatformFeature.localSessions)
                ? localComputerProfile(name: t.profiles.thisComputer)
                : null)
          : profilesById[tab.profileId];
      if (profile == null) {
        _tabs.remove(tab.tabId);
        changed = true;
        continue;
      }
      if (_sessions.containsKey(tab.tabId)) continue;
      if (tab.isRun) {
        _tabs.remove(tab.tabId);
        changed = true;
        continue;
      }
      _sessions[tab.tabId] = _offlineSession(tab, profile);
      changed = true;
    }
    if (!changed) return;
    _reconcileSessionOrder();
    unawaited(_saveSessionUiState());
    notifyListeners();
  }

  /// The row a tab has while nothing is connected behind it.
  ActiveSessionView _offlineSession(SessionTab tab, SshProfile profile) =>
      ActiveSessionView(
        id: tab.tabId,
        profile: tab.withoutAgent ? profile.copyWith(useAgent: false) : profile,
        connectedAt: tab.lastSeen,
        muxName: tab.muxName,
        multiplexer: tab.multiplexer,
      )..dropped = true;

  void _reconcileSessionOrder({bool preserveMissingLastActive = false}) {
    final knownIds = _sessions.keys.toSet();
    _sessionOrder.removeWhere((id) => !knownIds.contains(id));
    _splits.removeWhere(
      (split) =>
          !knownIds.contains(split.first) || !knownIds.contains(split.second),
    );
    final missing =
        _sessions.values
            .where((session) => !_sessionOrder.contains(session.id))
            .toList()
          ..sort((a, b) => a.connectedAt.compareTo(b.connectedAt));
    _sessionOrder.addAll(missing.map((session) => session.id));
    if (!preserveMissingLastActive &&
        _lastActiveSessionId != null &&
        !knownIds.contains(_lastActiveSessionId)) {
      _lastActiveSessionId = null;
    }
  }

  Future<void> setActiveSession(String sessionId) async {
    if (_lastActiveSessionId == sessionId) return;
    _lastActiveSessionId = sessionId;
    if (_clearSeen()) notifyListeners();
    await _saveSessionUiState();
  }

  void reorderSessions(List<String> sessionIds) {
    final knownIds = _sessions.keys.toSet();
    final seen = <String>{};
    final next = <String>[
      ...sessionIds.where((id) => knownIds.contains(id) && seen.add(id)),
      ..._sessionOrder.where((id) => knownIds.contains(id) && seen.add(id)),
    ];
    if (listEquals(next, _sessionOrder)) return;
    _sessionOrder
      ..clear()
      ..addAll(next);
    unawaited(_saveSessionUiState());
  }

  void addSnippetRunListener(
    void Function(String runId, int exitCode) listener,
  ) => _snippetRunListeners.add(listener);

  void removeSnippetRunListener(
    void Function(String runId, int exitCode) listener,
  ) => _snippetRunListeners.remove(listener);

  /// Opens the shell for [profile], attaching to the Termphin agent when one
  /// is enabled and the host supports it.
  ///
  /// [resume] continues a dropped session in place on the same object rather
  /// than replacing it, so the terminal showing it keeps listening; a run
  /// (`isRun`) never gets a mux name, since nothing about it is worth keeping
  /// alive on the server. The agent probe is cached per profile so a host
  /// already answered for in this process skips the extra round trip the
  /// user would otherwise watch in the connecting log; any failure to probe,
  /// install or verify the agent falls back to a plain, non-persistent shell
  /// instead of failing the connection. Output is staged until the replay
  /// handshake says whether the agent is continuing the screen in place or
  /// needs a full replay. The transport's `done` future is watched
  /// separately from `onError`, because the OS can abort a backgrounded
  /// socket in a way that would otherwise surface as an unhandled, fatal
  /// zone error rather than an ordinary disconnect. A PowerShell remote gets
  /// a throwaway resize nudge after the replay, since ConPTY buffers its
  /// first paint until a window-change reaches it and the attach client only
  /// picks up a resize sent after it has started polling its console.
  /// Latency is measured only after the replay, not before, so a reply
  /// queued behind the replay's own transfer times the transfer rather than
  /// the link. A connect failure while resuming leaves `outputPosition`
  /// alone, since it only moves once output is actually delivered - the
  /// session stays resumable on the next attempt. A failure on a tab that was
  /// connected before leaves it as an offline row, the way it is after a
  /// restart: its shell is still on the server. A classified
  /// [SshConnectException] is rethrown as itself, to keep its classification;
  /// anything else loses the doubled `Exception:` prefix a bare rethrow
  /// would otherwise leave behind.
  Future<ActiveSessionView> startSession(
    SshProfile profile, {
    String? sessionId,
    String? muxName,
    int initialWidth = 80,
    int initialHeight = 24,
    bool replayRemoteHistory = false,
    bool isRun = false,
    bool resume = false,
    void Function(String message)? onConnectionLog,
  }) async {
    final id = sessionId ?? _uuid.v4();
    final existing = _sessions[id];
    if (existing != null && !existing.dropped) return existing;
    final resuming = resume && existing != null && canResume(id);
    if (!resuming) existing?.dispose();

    final isLocal = profile.isLocal;
    final agentEnabled =
        isLocal || (remoteAgentSetting.value && profile.useAgent);
    final tab = _registerTab(
      id,
      profile,
      muxName: isRun ? '' : muxName,
      multiplexer: agentEnabled && !isRun
          ? Multiplexer.termphin
          : Multiplexer.none,
      isRun: isRun,
    );
    final SshService? service = isLocal ? null : _serviceFactory();
    final LocalAgentTransport? localTransport = isLocal
        ? _localTransportFactory()
        : null;
    final SessionTransport transport = service ?? localTransport!;
    final resumeFrom = resuming ? existing.outputPosition : null;
    final ActiveSessionView session;
    if (resuming) {
      session = existing;
      _retireTransport(session);
      session
        ..profile = profile
        ..sshService = service
        ..transport = transport
        ..dropped = false
        ..connecting = true
        ..resumedInPlace = false
        ..ptyOpensAt(initialWidth, initialHeight);
    } else {
      session = ActiveSessionView(
        id: id,
        profile: profile,
        connectedAt: DateTime.now(),
        muxName: tab.muxName,
        multiplexer: tab.multiplexer,
        sshService: service,
        transport: transport,
        isRun: isRun,
        connecting: true,
        columns: initialWidth,
        rows: initialHeight,
      );
    }
    _sessions[id] = session;
    _watchNotifications(session);
    notifyListeners();
    _typedPasswords.removeWhere((id, _) => !_tabs.containsKey(id));
    final typed = _typedPasswords.putIfAbsent(id, TypedPasswords.new)..begin();

    try {
      var backend = tab.multiplexer;
      String? binary;
      String? agentOperatingSystem;
      String? attach;

      if (isLocal) {
        onConnectionLog?.call(t.connectionLog.checkingAgent);
        binary = await _localAgentService.ensureInstalled();
        final isWindows = _localAgentService.isWindows;
        session.remoteShellType = isWindows
            ? RemoteShellType.powershell
            : RemoteShellType.unix;
        backend = Multiplexer.termphin;
        session
          ..multiplexer = backend
          ..muxName = tab.muxName
          ..agentBinary = (path: binary, isWindows: isWindows);
      } else {
        final sshService = service!;
        onConnectionLog?.call(
          t.connectionLog.connectingTo(
            host: displayHost(profile.host),
            port: profile.port,
          ),
        );
        await sshService.connect(
          profile,
          onAuthMessage: onConnectionLog,
          onConnectionLog: onConnectionLog,
          onHostKeyPrompt: _trustedOnce.answering(hostKeyPrompt, tab: id),
          onKeyboardInteractive: typed.answering(keyboardInteractivePrompt),
        );
        onConnectionLog?.call(t.connectionLog.authSuccessful);
        session.remoteShellType = await sshService.detectRemoteShell();

        String? agentVersion;
        if (tab.muxName.isEmpty) {
          backend = Multiplexer.none;
        } else if (backend == Multiplexer.termphin) {
          var probeStatus = _agentProbes.get(profile.id);
          if (probeStatus == null) {
            onConnectionLog?.call(t.connectionLog.checkingAgent);
            probeStatus = await _remoteAgentService.probe(sshService.client!);
          }
          if (!probeStatus.supported) {
            backend = Multiplexer.none;
          } else {
            try {
              session.agentInstalled = switch (probeStatus.publicStatus.state) {
                RemoteAgentState.missing ||
                RemoteAgentState.repair ||
                RemoteAgentState.updateAvailable => true,
                _ => false,
              };
              final agent = await _remoteAgentService.ensureForAttach(
                sshService.client!,
                probed: probeStatus,
              );
              binary = agent.binaryPath;
              agentOperatingSystem = agent.publicStatus.operatingSystem;
              agentVersion =
                  agent.publicStatus.remoteVersion ??
                  agent.publicStatus.bundledVersion;
              _agentProbes.put(profile.id, agent);
              await _recordAgentStatus(profile.id, agent.publicStatus);
            } catch (error) {
              _agentProbes.forget(profile.id);
              onConnectionLog?.call(
                t.connectionLog.agentUnavailable(error: error),
              );
              backend = Multiplexer.none;
            }
          }
        }

        attach = backend == Multiplexer.none || binary == null
            ? null
            : _mux.attachCommand(
                backend,
                binary,
                tab.muxName,
                replayRemoteHistory,
                operatingSystem: agentOperatingSystem,
                resumeFrom: RemoteMuxCommands.agentCanResume(agentVersion)
                    ? resumeFrom
                    : null,
                control:
                    RemoteMuxCommands.agentCanControl(agentVersion) &&
                    (agentOperatingSystem != 'Windows' ||
                        RemoteMuxCommands.agentTakesDeviceCommands(
                          agentVersion,
                        )),
                device: RemoteMuxCommands.agentTakesDeviceCommands(agentVersion)
                    ? deviceDescription
                    : null,
              );
        session
          ..multiplexer = backend
          ..muxName = attach == null ? null : tab.muxName
          ..agentBinary = attach == null || binary == null
              ? null
              : (path: binary, isWindows: agentOperatingSystem == 'Windows');
      }

      session
        ..masterVersion = null
        ..masterChecked = false
        ..attachExit = null
        ..control.value = null;
      if (backend != Multiplexer.termphin) session.frontProgram.value = null;
      final replayWaiter = ReplayWaiter(
        enabled: replayRemoteHistory && backend == Multiplexer.termphin,
      );
      var staging = resuming && replayWaiter.enabled;
      final staged = <Uint8List>[];
      final offsetCounter = OutputOffsetCounter();
      late final OscMarkerTracker markerTracker;
      markerTracker = OscMarkerTracker((payload) {
        offsetCounter.onOsc(payload, markerTracker.position);
        replayWaiter.onOsc(payload);
        _handleSnippetMarker(payload);
        if (payload == '5381;termphin-reboot-restored') {
          session.notifyRebootRestored();
        }
        final master = masterVersionFrom(payload);
        if (master != null) {
          session.masterVersion = master;
          _announceDevice(session);
        }
        final control = SessionControl.parse(payload);
        if (control != null) session.control.value = control;
        final program = frontProgramFrom(payload);
        if (program != null) session.frontProgram.value = program;
        session.attachExit = attachExitFrom(payload) ?? session.attachExit;
        final renamed = newNameFrom(payload);
        if (renamed != null) unawaited(_followRename(session, renamed));
        _handleCwdMarker(session, payload);
      });
      session.serviceOutputSubscription = transport.output.listen((bytes) {
        replayWaiter.onOutput();
        service?.quality.heard();
        markerTracker.consume(bytes);
        if (!session.masterChecked && backend == Multiplexer.termphin) {
          session.masterChecked = true;
        }
        offsetCounter.onChunk(bytes.length);
        if (staging) {
          staged.add(bytes);
          return;
        }
        session.outputPosition = offsetCounter.position;
        session.deliverOutput(bytes);
      }, onError: (_) => markSessionDropped(id));

      onConnectionLog?.call(t.connectionLog.openingSession);
      if (localTransport != null) {
        await localTransport.start(
          binary: binary!,
          sessionName: tab.muxName,
          columns: initialWidth,
          rows: initialHeight,
          replay: true,
          control: true,
          device: deviceDescription,
          workingDirectory: _localAgentService.homeDirectoryPath,
        );
        session.sessionDoneSubscription = localTransport.exitCode
            .asStream()
            .listen(
              (code) => code == 0
                  ? _shellClosed(id, ended: true)
                  : unawaited(_askWhetherEnded(session)),
              onError: (_) => markSessionDropped(id),
            );
      } else {
        final sshSession = await service!.startShell(
          width: initialWidth,
          height: initialHeight,
          command: attach,
        );
        session.sessionDoneSubscription = sshSession.done.asStream().listen((
          _,
        ) {
          final attachExit = session.attachExit ?? 0;
          if (sshSession.exitCode != null && attachExit != 0) {
            unawaited(_askWhetherEnded(session));
            return;
          }
          _shellClosed(
            id,
            ended: shellEndedOnServer(
              exitCode: sshSession.exitCode,
              signalled: sshSession.exitSignal != null,
              persistent: backend.isPersistent,
            ),
          );
        }, onError: (_) => markSessionDropped(id));
      }
      service?.onConnectionLost = () => markSessionDropped(id);
      service?.startHealthCheck(
        foreground: _foreground,
        resumable: backend.isPersistent,
      );
      await replayWaiter.wait();
      if (staging) {
        staging = false;
        if (replayWaiter.resumed) {
          staged.forEach(session.deliverOutput);
          session.resumedInPlace = true;
        } else {
          session.restartTerminal(
            Uint8List.fromList([for (final chunk in staged) ...chunk]),
          );
        }
        session.outputPosition = offsetCounter.position;
        staged.clear();
      }
      service?.measureLatency();
      if (session.remoteShellType == RemoteShellType.powershell) {
        final nudgedHeight = initialHeight > 1
            ? initialHeight - 1
            : initialHeight + 1;
        transport.resizeTerminal(initialWidth, nudgedHeight);
        transport.resizeTerminal(initialWidth, initialHeight);
      }

      _tabs[id] = tab.copyWith(
        lastSeen: DateTime.now(),
        detached: false,
        multiplexer: backend,
        wasConnected: true,
      );
      if (!_sessionOrder.contains(id)) _sessionOrder.add(id);
      await _saveSessionUiState();
      session.connecting = false;
      notifyListeners();
      onConnectionLog?.call(t.connectionLog.sessionReady);
      return session;
    } catch (error) {
      if (resuming) {
        session
          ..dropped = true
          ..connecting = false;
        _retireTransport(session);
      } else if (identical(_sessions[id], session)) {
        final kept = _tabs[id];
        if (kept == null || isRun) {
          _sessions.remove(id);
        } else {
          _sessions[id] = _offlineSession(kept, profile);
        }
        session.dispose();
      }
      await transport.disconnect();
      notifyListeners();
      switch (SshConnectException.causeOf(error)) {
        case SshFailureReason.authFailed ||
            SshFailureReason.answerRefused ||
            SshFailureReason.authError:
          typed.forget();
        default:
      }
      if (error is SshConnectException) rethrow;
      throw Exception(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  SessionTab _registerTab(
    String id,
    SshProfile profile, {
    String? muxName,
    Multiplexer multiplexer = Multiplexer.termphin,
    bool isRun = false,
  }) {
    final existing = _tabs[id];
    if (existing != null && (muxName == null || existing.muxName == muxName)) {
      return existing;
    }
    return SessionTab(
      tabId: id,
      profileId: profile.id,
      muxName: muxName ?? SessionTab.generateMuxName(),
      lastSeen: DateTime.now(),
      multiplexer: multiplexer,
      isRun: isRun,
      withoutAgent: !profile.useAgent,
    );
  }

  /// Whether a dropped session can pick its output up where it stopped
  /// rather than replaying: the agent said where it stood, and the shell is
  /// one whose bytes arrive as the agent counted them.
  bool canResume(String sessionId) {
    final session = _sessions[sessionId];
    return session != null &&
        session.dropped &&
        !session.isDisposed &&
        !session.isRun &&
        session.outputPosition != null &&
        session.multiplexer == Multiplexer.termphin &&
        session.remoteShellType == RemoteShellType.unix;
  }

  /// Detaches a session from its transport without closing the session, so
  /// nothing the old transport still says reaches it.
  void _retireTransport(ActiveSessionView session) {
    unawaited(session.serviceOutputSubscription?.cancel());
    session.serviceOutputSubscription = null;
    unawaited(session.sessionDoneSubscription?.cancel());
    session.sessionDoneSubscription = null;
    final old = session.transport;
    if (old == null) return;
    old.onConnectionLost = null;
    if (old is SshService) {
      old.stopHealthCheck();
    }
    unawaited(old.disconnect());
  }

  /// Gives up a connect that is still on its way to the server, whose
  /// [startSession] then fails at once instead of waiting out its timeout.
  /// False, with nothing done, once the server has let us in or the user has
  /// been asked something.
  bool abandonConnect(String sessionId) {
    final session = _sessions[sessionId];
    final service = session?.sshService;
    if (session == null || service == null) return false;
    if (session.dropped || !session.connecting || !service.isReaching) {
      return false;
    }
    unawaited(service.disconnect());
    return true;
  }

  Future<void> disconnectSession(String sessionId) async {
    final session = _sessions.remove(sessionId);
    session?.dispose();
    await session?.transport?.disconnect();
    notifyListeners();
  }

  /// Tears down the throwaway session behind a finished snippet run. Nothing
  /// of it survives on the server, so the tab record goes with it.
  Future<void> endRunSession(String sessionId) async {
    _tabs.remove(sessionId);
    _sessionOrder.remove(sessionId);
    await disconnectSession(sessionId);
    unawaited(_saveTabs());
  }

  Future<void> stopSession(
    String sessionId, {
    bool preserveOrder = false,
  }) async {
    final tab = _tabs[sessionId];
    final persistent =
        tab != null &&
        (_sessions[sessionId]?.multiplexer.isPersistent ?? false);
    if (persistent) {
      _tabs[sessionId] = tab.copyWith(lastSeen: DateTime.now(), detached: true);
    } else {
      _tabs.remove(sessionId);
    }
    await _closeTab(
      sessionId,
      preserveOrder: preserveOrder,
      forget: !persistent,
    );
  }

  /// Forgets the tab at once, then kills its session on the server.
  ///
  /// The tab goes first so nothing on screen waits on the server. The kill
  /// rides the tab's own connection, which stays open until it is done; one
  /// that does not answer within [_liveClientStallTimeout] - a link that died
  /// without the socket noticing yet - is abandoned for a fresh connection.
  /// Throws when the session could not be ended, after the tab is gone.
  Future<void> endSession(String sessionId) async {
    final session = _sessions[sessionId];
    final transport = session?.transport;
    final service = session?.sshService;
    final name = session?.muxName;
    _tabs.remove(sessionId);
    await _closeTab(
      sessionId,
      preserveOrder: false,
      forget: true,
      disconnect: false,
    );
    try {
      if (session != null && name != null) {
        if (session.profile.isLocal) {
          await _localAgentService.kill(name);
        } else {
          await _killEnded(session, name, service?.client);
        }
      }
    } finally {
      _trustedOnce.forget(sessionId);
      await transport?.disconnect();
    }
  }

  Future<void> _killEnded(
    ActiveSessionView session,
    String name,
    SSHClient? client,
  ) async {
    final backend = session.multiplexer;
    if (client != null && !client.isClosed) {
      try {
        await _mux
            .kill(client, name, backend, binary: session.agentBinary)
            .timeout(_liveClientStallTimeout);
        return;
      } on TimeoutException {
        return _withTemporaryClient(
          session.profile,
          (fresh) => _killOrConfirmGone(fresh, name, backend),
        );
      }
    }
    await _withClient(
      session.profile,
      (other) => _mux.kill(other, name, backend),
    );
  }

  /// The retry after a stalled kill, which may have landed anyway. A second
  /// kill fails against a session the first one already ended, so a failure
  /// is checked against the server's own list before it counts.
  Future<void> _killOrConfirmGone(
    SSHClient client,
    String name,
    Multiplexer backend,
  ) async {
    try {
      await _mux.kill(client, name, backend);
    } catch (_) {
      final listed = await _mux.list(client);
      final stillThere =
          !listed.agent.usable ||
          listed.sessions.any((remote) => remote.name == name);
      if (stillThere) rethrow;
    }
  }

  /// Drops a tab's bookkeeping without touching the server - the escape
  /// hatch for a persistent session the app lost track of (server rebuilt,
  /// agent state wiped by an outage, ...), where [endSession] would just
  /// fail against a remote that no longer has anything to kill and leave
  /// the stale tab stuck forever.
  Future<void> forgetTab(String sessionId) async {
    _tabs.remove(sessionId);
    await _closeTab(sessionId, preserveOrder: false, forget: true);
  }

  Future<void> _closeTab(
    String sessionId, {
    required bool preserveOrder,
    required bool forget,
    bool disconnect = true,
  }) async {
    _typedPasswords.remove(sessionId);
    if (disconnect) _trustedOnce.forget(sessionId);
    if (forget) _unfinishedUploads.remove(sessionId);
    final session = _sessions[sessionId];
    if (forget) {
      _sessions.remove(sessionId);
    } else if (session != null) {
      session.dropped = true;
    }
    session?.dispose();
    try {
      if (disconnect) await session?.transport?.disconnect();
    } finally {
      if (!preserveOrder) {
        _sessionOrder.remove(sessionId);
        if (_lastActiveSessionId == sessionId) {
          final active = activeSessions;
          _lastActiveSessionId = active.isEmpty ? null : active.last.id;
        }
      }
      await _saveSessionUiState();
      notifyListeners();
    }
  }

  /// Lists the server's sessions for [profile], pruning local tabs that have
  /// disappeared from it.
  ///
  /// Pruning only runs with a usable agent: an empty list from a host whose
  /// agent failed to probe means "could not ask", not "nothing there", and
  /// pruning on that would delete every tab over one bad connection.
  Future<List<RemoteMuxSession>> listRemoteSessions(
    SshProfile profile, {
    CancelToken? cancel,
  }) async {
    if (profile.isLocal) {
      cancel?.throwIfCancelled();
      final sessions = await _race(cancel, _localAgentService.list());
      if (_pruneMissingRemoteTabs(profile.id, sessions) > 0) {
        unawaited(_saveSessionUiState());
        notifyListeners();
      }
      return sessions;
    }
    return _withClient(profile, idempotent: true, cancel: cancel, (
      client,
    ) async {
      final listed = await _mux.list(client);
      await _recordAgentStatus(profile.id, listed.agent.publicStatus);
      if (listed.agent.usable &&
          _pruneMissingRemoteTabs(profile.id, listed.sessions) > 0) {
        unawaited(_saveSessionUiState());
        notifyListeners();
      }
      return listed.sessions;
    });
  }

  /// Drops the offline tabs for [profileId] that [remote] does not account
  /// for - sessions that died with their host, leaving a tab nothing answers
  /// for. A live transport is better proof than the listing, so those stay,
  /// as do plain SSH tabs, which the list says nothing about.
  int _pruneMissingRemoteTabs(String profileId, List<RemoteMuxSession> remote) {
    final alive = {
      for (final session in remote) (session.name, session.multiplexer),
    };
    final stale = _tabs.values
        .where(
          (tab) =>
              tab.profileId == profileId &&
              tab.multiplexer.isPersistent &&
              !alive.contains((tab.muxName, tab.multiplexer)) &&
              (_sessions[tab.tabId]?.dropped ?? true),
        )
        .map((tab) => tab.tabId)
        .toList();
    for (final tabId in stale) {
      _tabs.remove(tabId);
      _sessions.remove(tabId)?.dispose();
      _sessionOrder.remove(tabId);
    }
    return stale.length;
  }

  /// Drops the offline tabs for [profileId] whose `termphin-agent` session
  /// the agent's latest presence report no longer lists - a session ended
  /// on the server or from another device. Tabs of other multiplexers stay,
  /// since the agent reports only its own sessions, and so does any tab with
  /// a live transport. Returns how many went.
  int pruneReportedSessions(String profileId, Set<String> alive) {
    final stale = _tabs.values
        .where(
          (tab) =>
              tab.profileId == profileId &&
              tab.multiplexer == Multiplexer.termphin &&
              !alive.contains(tab.muxName) &&
              (_sessions[tab.tabId]?.dropped ?? true),
        )
        .map((tab) => tab.tabId)
        .toList();
    for (final tabId in stale) {
      _tabs.remove(tabId);
      _sessions.remove(tabId)?.dispose();
      _sessionOrder.remove(tabId);
    }
    if (stale.isNotEmpty) {
      unawaited(_saveTabs());
      unawaited(_saveSessionUiState());
      notifyListeners();
    }
    return stale.length;
  }

  /// Kills [name] on [profile]'s server. The tabs bound to it are forgotten
  /// before the server is asked, so they leave the screen without waiting on
  /// a connection that may take seconds to open. A session of the same name on
  /// another machine is not touched.
  Future<void> killRemoteSession(
    SshProfile profile,
    String name, {
    Multiplexer? multiplexer,
  }) async {
    final backend =
        multiplexer ?? _backendFor(profile.id, name) ?? Multiplexer.termphin;
    final bound = _tabs.values
        .where(
          (tab) =>
              tab.profileId == profile.id &&
              tab.muxName == name &&
              tab.multiplexer == backend,
        )
        .map((tab) => tab.tabId)
        .toList();
    for (final tabId in bound) {
      _tabs.remove(tabId);
      _sessionOrder.remove(tabId);
      await disconnectSession(tabId);
    }
    if (bound.isNotEmpty) {
      unawaited(_saveSessionUiState());
      notifyListeners();
    }
    if (profile.isLocal) {
      await _localAgentService.kill(name);
      return;
    }
    await _withClient<void>(
      profile,
      (client) => _mux.kill(client, name, backend),
    );
  }

  /// Starts again on [profile]'s server every session a restart of it
  /// stopped, without opening or attaching a tab: they run there as if they
  /// had never stopped, and attach like any other when opened. Returns the
  /// names started.
  Future<List<String>> restoreRemoteSessions(SshProfile profile) =>
      _withClient<List<String>>(profile, _mux.restore);

  Future<void> renameSession(String sessionId, String newName) async {
    _mux.validateMuxName(newName);
    final session = _sessions[sessionId];
    final current = session?.muxName;
    if (session == null ||
        current == null ||
        session.transport == null ||
        session.dropped) {
      throw Exception('Session not connected.');
    }
    if (session.profile.isLocal) {
      await _localAgentService.rename(current, newName);
    } else {
      final client = session.sshService?.client;
      if (client == null) {
        throw Exception('Session not connected.');
      }
      await _mux.rename(client, current, newName, session.multiplexer);
    }
    session.muxName = newName;
    final tab = _tabs[sessionId];
    if (tab != null) _tabs[sessionId] = tab.copyWith(muxName: newName);
    unawaited(_saveTabs());
    notifyListeners();
  }

  /// Takes over the name another device gave the session: the next attach
  /// asks for it by name, and under the old one would start a new shell. Any
  /// program can print the marker, so the server's own list decides.
  Future<void> _followRename(ActiveSessionView session, String name) async {
    final before = session.muxName;
    if (session.multiplexer != Multiplexer.termphin ||
        before == null ||
        before == name) {
      return;
    }
    final List<RemoteMuxSession> listed;
    try {
      listed = await listRemoteSessions(session.profile);
    } catch (_) {
      return;
    }
    final names = {for (final remote in listed) remote.name};
    if (!names.contains(name) ||
        names.contains(before) ||
        session.muxName != before) {
      return;
    }
    session.muxName = name;
    final tab = _tabs[session.id];
    if (tab != null) _tabs[session.id] = tab.copyWith(muxName: name);
    unawaited(_saveTabs());
    notifyListeners();
  }

  Future<void> renameRemoteSession(
    SshProfile profile,
    String oldName,
    String newName, {
    Multiplexer? multiplexer,
  }) async {
    _mux.validateMuxName(newName);
    final backend =
        multiplexer ?? _backendFor(profile.id, oldName) ?? Multiplexer.termphin;
    if (profile.isLocal) {
      await _localAgentService.rename(oldName, newName);
    } else {
      await _withClient<void>(
        profile,
        (client) => _mux.rename(client, oldName, newName, backend),
      );
    }
    var changed = false;
    for (final tab
        in _tabs.values
            .where(
              (tab) =>
                  tab.profileId == profile.id &&
                  tab.muxName == oldName &&
                  tab.multiplexer == backend,
            )
            .toList()) {
      _tabs[tab.tabId] = tab.copyWith(muxName: newName);
      _sessions[tab.tabId]?.muxName = newName;
      changed = true;
    }
    if (changed) {
      unawaited(_saveTabs());
      notifyListeners();
    }
  }

  Multiplexer? _backendFor(String profileId, String muxName) {
    for (final tab in _tabs.values) {
      if (tab.profileId == profileId && tab.muxName == muxName) {
        return tab.multiplexer;
      }
    }
    return null;
  }

  Future<RemoteAgentStatus> probeAgent(SshProfile profile) async {
    final status = await _withClient(
      profile,
      idempotent: true,
      _remoteAgentService.probe,
    );
    _agentProbes.put(profile.id, status);
    await _recordAgentStatus(profile.id, status.publicStatus);
    return status.publicStatus;
  }

  /// Installs or repairs the Termphin agent on [profile].
  ///
  /// Not idempotent: a re-run would upload the binary a second time, over
  /// the copy the first attempt may still be writing.
  Future<RemoteAgentStatus> updateAgent(SshProfile profile) async {
    final status = await _withClient(
      profile,
      (client) => _remoteAgentService.install(client),
    );
    _agentProbes.put(profile.id, status);
    await _recordAgentStatus(profile.id, status.publicStatus);
    return status.publicStatus;
  }

  Future<void> _recordAgentStatus(
    String profileId,
    RemoteAgentStatus status,
  ) async {
    _agentStatuses[profileId] = status;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      '$_agentStatusPrefix$profileId',
      jsonEncode(status.toJson()),
    );
    notifyListeners();
  }

  String adoptRemoteSession(
    SshProfile profile,
    String muxName, {
    Multiplexer multiplexer = Multiplexer.termphin,
  }) {
    final existing = _tabs.values.firstWhere(
      (tab) =>
          tab.muxName == muxName &&
          tab.profileId == profile.id &&
          tab.multiplexer == multiplexer,
      orElse: () => SessionTab(
        tabId: _uuid.v4(),
        profileId: profile.id,
        muxName: muxName,
        lastSeen: DateTime.now(),
        multiplexer: multiplexer,
      ),
    );
    var changed = false;
    if (!_tabs.containsKey(existing.tabId)) {
      _tabs[existing.tabId] = existing;
      changed = true;
    }
    if (!_sessions.containsKey(existing.tabId)) {
      _sessions[existing.tabId] = ActiveSessionView(
        id: existing.tabId,
        profile: profile,
        connectedAt: existing.lastSeen,
        muxName: existing.muxName,
        multiplexer: existing.multiplexer,
      )..dropped = true;
      changed = true;
    }
    if (changed) {
      unawaited(_saveTabs());
      notifyListeners();
    }
    return existing.tabId;
  }

  /// Writes [data] to [sessionId]'s transport and feeds predictive echo.
  ///
  /// A dropped session still writes - nothing is listening on the far end
  /// anyway - but skips noting the input, since keys typed into a dead
  /// transport go nowhere and should not be drawn as if they had. Nothing
  /// is sent while another device holds the session: its master would drop
  /// it, and predictive echo would draw keys that never land.
  void sendInput(String sessionId, Uint8List data) {
    final session = _sessions[sessionId];
    final transport = session?.transport;
    if (session == null || transport == null) return;
    if (session.watching) return;
    transport.write(
      session.terminal.win32InputMode ? forWin32Console(data) : data,
    );
    if (session.dropped) return;
    session.noteInput(data);
    if (terminalSettings.predictiveEcho.value) {
      final service = session.sshService;
      if (service != null) {
        _confirmReceipt(session, service);
      }
    }
  }

  /// Asks the server to confirm it has everything sent so far, which is how
  /// predictive echo knows the screen has caught up with the keyboard. One
  /// request out at a time: input sent meanwhile is covered by the next.
  void _confirmReceipt(ActiveSessionView session, SshService service) {
    if (session.confirmingInput) {
      session.inputAwaitingReceipt = true;
      return;
    }
    session.confirmingInput = true;
    final seq = session.inputSeq;
    unawaited(
      service
          .confirmReceipt()
          .then((_) => session.noteInputReceived(seq), onError: (_) {})
          .whenComplete(() {
            session.confirmingInput = false;
            if (session.inputAwaitingReceipt) {
              session.inputAwaitingReceipt = false;
              _confirmReceipt(session, service);
            }
          }),
    );
  }

  /// A window-change the server can act on.
  ///
  /// Nothing above here guarantees a positive size: a viewport measured while
  /// the keyboard covers the pane comes out at zero rows or fewer, and a
  /// negative int is sent as a uint32 - the server reads -1 as 4294967295
  /// rows and the remote shell dies on the next screenful of output. A
  /// terminal that small is unusable either way, so the floor costs nothing.
  void resize(String sessionId, int width, int height) {
    _sessions[sessionId]?.transport?.resizeTerminal(
      math.max(1, width),
      math.max(1, height),
    );
  }

  /// Runs a short-lived shell [command] on this computer without SSH.
  Future<Uint8List> execLocal(String command) =>
      _localAgentService.runShellCommand(command);

  Future<Uint8List> exec(String sessionId, String command) async {
    final session = _sessions[sessionId];
    if (session != null && session.profile.isLocal) {
      if (session.connecting || session.dropped) {
        throw Exception('Session not connected.');
      }
      return execLocal(command);
    }
    final client = session?.sshService?.client;
    if (client == null || client.isClosed) {
      throw Exception('Session not connected.');
    }
    return client.run(command);
  }

  Future<void> openTunnel(
    String sessionId,
    String ruleId,
    String ruleType,
    int localPort,
    String remoteHost,
    int remotePort, [
    String localHost = 'localhost',
  ]) async {
    final service = _sessions[sessionId]?.sshService;
    if (service == null || !service.isAlive) {
      throw Exception('Session not connected.');
    }
    if (ruleType == 'local') {
      await service.startLocalForward(
        ruleId,
        localPort,
        remoteHost,
        remotePort,
      );
    } else {
      await service.startRemoteForward(
        ruleId,
        remotePort,
        localHost,
        localPort,
      );
    }
  }

  Future<void> closeTunnel(
    String sessionId,
    String ruleId,
    String ruleType,
  ) async {
    final service = _sessions[sessionId]?.sshService;
    if (service == null) return;
    if (ruleType == 'local') {
      service.stopLocalForward(ruleId);
    } else {
      service.stopRemoteForward(ruleId);
    }
  }

  /// How long a live transport gets to answer before it is treated as stalled.
  /// The health check catches a dead socket eventually, but an already-issued
  /// command can outlive that, and a fresh connection beats waiting on TCP.
  static const _liveClientStallTimeout = Duration(seconds: 8);

  SSHClient? _liveClientFor(String profileId) {
    for (final session in _sessions.values) {
      if (session.profile.id != profileId || session.dropped) continue;
      final client = session.sshService?.client;
      if (client != null && !client.isClosed) return client;
    }
    return null;
  }

  /// Runs [operation] over this profile's live transport when one is up, and
  /// over a short-lived connection otherwise.
  ///
  /// A full handshake is a TCP round trip, a key exchange and an auth - far
  /// too much to pay on a mobile link for a single `list` when a connection
  /// to the same host is already open.
  ///
  /// [idempotent] marks an operation that is safe to run twice, which is what
  /// allows a stalled live transport to be abandoned for a fresh connection.
  /// A rename or a kill cannot be replayed, so those report the failure
  /// instead of risking a second execution.
  /// [cancel] gives up on the operation the moment it trips. Over a live
  /// transport that is only this caller's wait being abandoned - the session
  /// it belongs to is somebody else's and stays up. Over a short-lived
  /// connection it tears the connection down, which is the difference between
  /// stopping a load and merely looking away from one.
  Future<T> _withClient<T>(
    SshProfile profile,
    Future<T> Function(SSHClient client) operation, {
    bool idempotent = false,
    CancelToken? cancel,
  }) async {
    final live = _liveClientFor(profile.id);
    if (live == null) {
      return _withTemporaryClient(profile, operation, cancel: cancel);
    }
    if (!idempotent) return _race(cancel, operation(live));
    try {
      return await _race(
        cancel,
        operation(live).timeout(_liveClientStallTimeout),
      );
    } on TimeoutException {
      return _withTemporaryClient(profile, operation, cancel: cancel);
    }
  }

  /// Connects with [profile] and disconnects again, for the form's "Test
  /// connection" - the same path, prompts and failures a first session would
  /// hit, so a host key accepted here is the one that session will expect.
  /// Throws what [SshService.connect] throws.
  Future<void> testConnection(SshProfile profile, {CancelToken? cancel}) =>
      _withTemporaryClient(profile, (_) async {}, cancel: cancel);

  /// Adds [key] to the account [signIn] signs in to, then signs in with it to
  /// see that it works.
  ///
  /// Always over connections of its own, never a tab's: [signIn] may carry a
  /// password or another key given for this one copy. The check asks nothing
  /// and offers nothing but the key, so a password typed at a prompt cannot
  /// pass for the key working. [passphrase] unlocks [key] for the check, and
  /// without one a locked key is left unchecked. Cancelled once the key is
  /// there, it still says so.
  /// Throws what [SshService.connect] throws, or [KeyCopyException].
  Future<KeyCopyResult> copyKeyToServer(
    SshProfile signIn,
    SshKey key, {
    String? passphrase,
    CancelToken? cancel,
  }) async {
    final outcome = await _withTemporaryClient(
      signIn,
      (client) => addAuthorizedKey(
        client,
        key.publicKeyOpenSSH,
      ).timeout(_keyCopyTimeout),
      cancel: cancel,
    );
    final locked = SshKeyStorage.isEncryptedPem(key.privateKeyPem);
    if (locked && (passphrase == null || passphrase.isEmpty)) {
      return (outcome: outcome, check: KeyCheck.unknown);
    }
    final withKey = signIn.copyWith(
      authMethod: AuthMethod.privateKey,
      privateKey: key.privateKeyPem,
      passphrase: passphrase,
      clearPassphrase: passphrase == null,
      clearSshKeyId: true,
      clearPassword: true,
      clearSavedPasswordId: true,
    );
    final service = _serviceFactory();
    try {
      await _race(cancel, service.connect(withKey).timeout(_keyCopyTimeout));
      return (outcome: outcome, check: KeyCheck.works);
    } catch (error) {
      final refused = switch (SshFailureReason.of(error)) {
        SshFailureReason.authFailed ||
        SshFailureReason.answerRefused ||
        SshFailureReason.rsaKeyOldServer ||
        SshFailureReason.authError => true,
        _ => false,
      };
      return (
        outcome: outcome,
        check: refused ? KeyCheck.refused : KeyCheck.unknown,
      );
    } finally {
      await service.disconnect();
    }
  }

  static const _keyCopyTimeout = Duration(seconds: 30);

  /// Runs [operation] for a change the user asked for that needs the
  /// server but not their attention - switching a machine's notifications
  /// or live status: over [profile]'s live connection when one is up,
  /// otherwise over a short-lived one that never asks anything. A host key
  /// not already trusted, or a server that wants something typed (a code, a
  /// password not saved), is refused rather than prompted for, so no host
  /// key is ever accepted blind; and a machine that has not answered within
  /// [connectWithin] is taken to be away. [operation] itself gets
  /// [finishWithin], upload of the agent included, so a server that stops
  /// answering halfway leaves no connection open and nothing waiting on it
  /// for good. Throws what [SshService.connect] throws, or
  /// [TimeoutException].
  Future<T> withQuietClient<T>(
    SshProfile profile,
    Future<T> Function(SSHClient client) operation, {
    Duration connectWithin = const Duration(seconds: 8),
    Duration finishWithin = const Duration(seconds: 30),
  }) async {
    final live = _liveClientFor(profile.id);
    if (live != null) return operation(live).timeout(finishWithin);
    final service = _serviceFactory();
    try {
      await service.connect(profile).timeout(connectWithin);
      return await operation(service.client!).timeout(finishWithin);
    } finally {
      await service.disconnect();
    }
  }

  /// Puts the agent on [profile]'s machine over [client] when it is missing
  /// or needs repair and the agent is on in settings, so a machine with live
  /// status switched on shows before its first session. Leaves a working
  /// agent alone, and a machine with a session of its own, open or opening,
  /// to that session, whose connect installs the agent too - two uploads at
  /// once would write the same file.
  Future<void> ensureAgentQuietly(SshProfile profile, SSHClient client) async {
    if (_sessions.values.any((session) => session.profile.id == profile.id)) {
      return;
    }
    var status = await _remoteAgentService.probe(client);
    final state = status.publicStatus.state;
    if (remoteAgentSetting.value &&
        profile.useAgent &&
        status.supported &&
        (state == RemoteAgentState.missing ||
            state == RemoteAgentState.repair)) {
      status = await _remoteAgentService.install(client, current: status);
    }
    _agentProbes.put(profile.id, status);
    await _recordAgentStatus(profile.id, status.publicStatus);
  }

  /// Installs or repairs the bundled local `termphin-agent` so local live
  /// status can report even before the user opens a session on this computer.
  Future<void> ensureLocalAgentQuietly() async {
    await _localAgentService.ensureInstalled();
  }

  /// Opens a short-lived [SSHClient] for [profile], runs [operation] on it
  /// and disconnects again.
  ///
  /// Carries the same host-key and keyboard-interactive prompts as a
  /// foreground connection: a session list or a rename is user-initiated
  /// too, and the first contact with a host can just as easily happen here
  /// as on a tab. The `finally` disconnect also runs on the cancelled path,
  /// which is what actually stops the handshake rather than leaving it to
  /// finish into nothing.
  Future<T> _withTemporaryClient<T>(
    SshProfile profile,
    Future<T> Function(SSHClient client) operation, {
    CancelToken? cancel,
  }) async {
    final service = _serviceFactory();
    try {
      cancel?.throwIfCancelled();
      await _race(
        cancel,
        service.connect(
          profile,
          onHostKeyPrompt: _trustedOnce.answering(hostKeyPrompt),
          onKeyboardInteractive: keyboardInteractivePrompt,
        ),
      );
      return await _race(cancel, operation(service.client!));
    } finally {
      await service.disconnect();
    }
  }

  Future<T> _race<T>(CancelToken? cancel, Future<T> operation) =>
      cancel == null ? operation : cancel.race(operation);

  void _handleCwdMarker(ActiveSessionView session, String payload) {
    const prefix = '5382;termphin-cwd;';
    if (!payload.startsWith(prefix)) return;
    final cwd = payload.substring(prefix.length);
    if (cwd.isNotEmpty) session.reportedCwd = cwd;
  }

  void _handleSnippetMarker(String payload) {
    const prefix = '5379;termphin;';
    if (!payload.startsWith(prefix)) return;
    final parts = payload.substring(prefix.length).split(';');
    if (parts.length != 2 || parts.first.isEmpty) return;
    final exitCode = int.tryParse(parts.last);
    if (exitCode == null) return;
    for (final listener in _snippetRunListeners.toList()) {
      listener(parts.first, exitCode);
    }
  }

  @override
  void dispose() {
    for (final session in _sessions.values) {
      session.dispose();
      unawaited(session.transport?.disconnect());
    }
    _sessions.clear();
    _snippetRunListeners.clear();
    unawaited(_returned.close());
    unawaited(_endedOnServer.close());
    super.dispose();
  }
}

/// Whether a shell channel that closed ended on the server, rather than with
/// the connection. Only a live connection carries an exit status, so one
/// arriving means the far end finished: a plain shell after `exit`, with
/// whatever status the shell left. A persistent session's attach client
/// exits 0 once the shell inside the session is gone, and with an error when
/// the attach itself failed, which a reconnect may well get past.
bool shellEndedOnServer({
  required int? exitCode,
  required bool signalled,
  required bool persistent,
}) {
  if (persistent) return exitCode == 0;
  return exitCode != null || signalled;
}
