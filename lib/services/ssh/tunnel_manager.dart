import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';

import '../../i18n/strings.g.dart';
import '../../models/ssh_profile.dart';
import '../../models/tunnel.dart';
import '../../utils/connection_error_text.dart';
import '../../utils/platform_info.dart';
import 'network_monitor.dart';
import 'ssh_prompts.dart';
import 'ssh_service.dart';
import 'ssh_session_manager.dart';
import 'trusted_once.dart';
import 'tunnel_bridge.dart';
import 'typed_passwords.dart';

/// What there is to say about a tunnel right now.
@immutable
class TunnelReport {
  const TunnelReport(this.status, {this.problem, this.needsSignIn = false});

  static const idle = TunnelReport(TunnelStatus.idle);

  final TunnelStatus status;

  /// What is wrong, said for the user. With [TunnelStatus.active] the tunnel
  /// is open but the last thing sent through it got nowhere.
  final String? problem;

  /// Whether it waits for the user to turn it on again, because the machine
  /// asks for a password, a code or an answer about its host key.
  final bool needsSignIn;

  bool get isOn => switch (status) {
    TunnelStatus.starting ||
    TunnelStatus.active ||
    TunnelStatus.waiting => true,
    TunnelStatus.idle || TunnelStatus.error => false,
  };

  @override
  bool operator ==(Object other) =>
      other is TunnelReport &&
      other.status == status &&
      other.problem == problem &&
      other.needsSignIn == needsSignIn;

  @override
  int get hashCode => Object.hash(status, problem, needsSignIn);
}

/// Keeps tunnels up without a terminal.
///
/// All tunnels of a machine share one connection. Where a session on that
/// machine is open they ride on the session's: a server that wants a code at
/// every sign-in would otherwise ask twice. Once that session goes, the
/// tunnels turned on by hand get a connection of their own, and the ones the
/// machine started go with it.
///
/// The ports on this device belong to the tunnel, not to the connection.
/// They stay open while it is made again, and whatever connects meanwhile
/// waits for it, so a page loading over a network change just loads late.
class TunnelManager extends ChangeNotifier {
  TunnelManager({
    SshSessionManager? sessions,
    SshService Function()? serviceFactory,
    NetworkMonitor? network,
    this.waitForLink = const Duration(seconds: 20),
    this.sessionHeadStart = const Duration(seconds: 10),
    this.steadyAfter = const Duration(seconds: 30),
  }) : _sessions = sessions ?? SshSessionManager.instance,
       _serviceFactory = serviceFactory ?? SshService.new,
       _network = network ?? NetworkMonitor.instance {
    _sessions.addListener(_onSessionsChanged);
    _networkSubscriptions = [
      _network.onRegained.listen((_) => _hurry()),
      _network.onHandover.listen((_) => _probe()),
    ];
  }

  static final instance = TunnelManager();

  final SshSessionManager _sessions;
  final SshService Function() _serviceFactory;
  final NetworkMonitor _network;
  late final List<StreamSubscription<void>> _networkSubscriptions;

  /// How long a program that connected waits for a connection being made.
  final Duration waitForLink;

  /// How long an open session of the same machine gets to reconnect first.
  final Duration sessionHeadStart;

  /// How long a connection has to last for its loss not to count as one more
  /// failed attempt. A server that signs in and hangs up would otherwise be
  /// dialled without a pause.
  final Duration steadyAfter;

  final Map<String, _Link> _links = {};

  /// The tunnels turned off by hand while their machine is open, which a
  /// reconnect of its session must not turn back on.
  final Map<String, Set<String>> _turnedOff = {};

  final _trustedOnce = TrustedOnce();
  bool _foreground = true;
  bool _disposed = false;

  /// Called with the address of a machine that answered.
  void Function(String profileId, String host)? onReached;

  /// How many tunnels are on, for whoever has to keep the app running.
  int get activeCount => _links.values
      .expand((link) => link.tunnels.values)
      .where((open) => open.report.isOn)
      .length;

  TunnelReport reportOf(String tunnelId) {
    for (final link in _links.values) {
      if (link.tunnels[tunnelId] case final open?) return open.report;
    }
    return TunnelReport.idle;
  }

  /// Turns [tunnel] on for the user, who may be asked to sign in.
  Future<void> start(Tunnel tunnel, SshProfile profile) async {
    _turnedOff[profile.id]?.remove(tunnel.id);
    await _open(tunnel, profile, withMachine: false, mayAsk: true);
  }

  /// Turns on those of [tunnels] that start with [profile], which a session
  /// just connected to.
  Future<void> machineConnected(
    SshProfile profile,
    Iterable<Tunnel> tunnels,
  ) async {
    if (!_machineIsOpen(profile.id)) return;
    final off = _turnedOff[profile.id] ?? const {};
    await Future.wait([
      for (final tunnel in tunnels)
        if (tunnel.profileId == profile.id &&
            tunnel.startsWithMachine &&
            !off.contains(tunnel.id))
          _open(tunnel, profile, withMachine: true, mayAsk: false),
    ]);
  }

  /// Turns the tunnel off, cutting what is going through it.
  void stop(String tunnelId) {
    for (final link in _links.values) {
      final open = link.tunnels.remove(tunnelId);
      if (open == null) continue;
      if (_machineIsOpen(link.profile.id)) {
        (_turnedOff[link.profile.id] ??= {}).add(tunnelId);
      }
      open.close();
      _releaseIfUnused(link);
      _changed();
      return;
    }
  }

  /// Takes in the saved tunnels as they are now: one that is gone is turned
  /// off, one that leads elsewhere is opened again, and [profiles] are what
  /// the next connection is made with.
  void update(Iterable<Tunnel> tunnels, Iterable<SshProfile> profiles) {
    final saved = {for (final tunnel in tunnels) tunnel.id: tunnel};
    final machines = {for (final profile in profiles) profile.id: profile};
    for (final link in _links.values.toList()) {
      link.profile = machines[link.profile.id] ?? link.profile;
      for (final open in link.tunnels.values.toList()) {
        final now = saved[open.tunnel.id];
        if (now == null) {
          stop(open.tunnel.id);
        } else if (now.sameRoute(open.tunnel)) {
          open.tunnel = now;
        } else {
          final wasOn = open.report.isOn;
          final machine =
              machines[now.profileId] ??
              (now.profileId == link.profile.id ? link.profile : null);
          open.close();
          link.tunnels.remove(now.id);
          if (wasOn && machine != null) {
            unawaited(
              _open(now, machine, withMachine: open.withMachine, mayAsk: false),
            );
          }
          _releaseIfUnused(link);
          _changed();
        }
      }
    }
  }

  void setForeground(bool foreground) {
    _foreground = foreground;
    for (final link in _links.values) {
      link.own?.setForeground(foreground);
    }
  }

  /// The app is back on screen. A system that froze it may have taken the
  /// ports and the connections with it without saying so: ports are opened
  /// again, and a connection that does not answer is replaced at once.
  Future<void> comeBack() async {
    if (platformHas(PlatformFeature.backgroundSuspension)) {
      for (final open in _allOpen().toList()) {
        await _listenAgain(open);
      }
    }
    _onSessionsChanged();
    for (final link in _links.values.toList()) {
      final carrier = link.carrier;
      if (carrier != null && !carrier.isAlive) _lost(link, carrier);
    }
    _probe();
    _hurry();
  }

  Iterable<_OpenTunnel> _allOpen() =>
      _links.values.expand((link) => link.tunnels.values);

  /// [mayAsk] says that the user is waiting for this very tunnel, so a
  /// question of the machine's can be put to them.
  Future<void> _open(
    Tunnel tunnel,
    SshProfile profile, {
    required bool withMachine,
    required bool mayAsk,
  }) async {
    final link = _links.putIfAbsent(profile.id, () => _Link(profile))
      ..profile = profile;
    final existing = link.tunnels[tunnel.id];
    if (existing != null && existing.report.isOn) {
      if (!withMachine) {
        existing.withMachine = false;
        if (existing.report.status == TunnelStatus.waiting) {
          link.mayAsk = true;
          _retryNow(link);
        }
      }
      return;
    }
    final open = _OpenTunnel(tunnel, withMachine: withMachine);
    link.tunnels[tunnel.id] = open;
    _changed();
    if (!await _listen(link, open)) return;
    final carrier = link.carrier;
    if (carrier != null && carrier.isAlive) {
      return _bringUp(link, open, carrier);
    }
    if (carrier != null) _lost(link, carrier);
    if (mayAsk) link.mayAsk = true;
    await _connect(link);
  }

  bool _holds(_Link link, _OpenTunnel open) =>
      !_disposed && identical(link.tunnels[open.tunnel.id], open);

  /// Opens the port of a local tunnel on this device.
  Future<bool> _listen(_Link link, _OpenTunnel open) async {
    final tunnel = open.tunnel;
    if (!tunnel.isLocal) return true;
    try {
      final server = await ServerSocket.bind(
        InternetAddress.loopbackIPv4,
        tunnel.localPort,
      );
      if (!_holds(link, open)) {
        unawaited(server.close());
        return false;
      }
      open.server = server;
      server.listen(
        (socket) => unawaited(_carry(link, open, socket)),
        onError: (Object _) {},
      );
      return true;
    } catch (error) {
      if (_holds(link, open)) {
        _fail(
          open,
          TunnelReport(
            TunnelStatus.error,
            problem: portProblem(
              error,
              tunnel.localPort,
              holder: _allOpen()
                  .where(
                    (other) =>
                        other.server != null &&
                        other.tunnel.localPort == tunnel.localPort,
                  )
                  .firstOrNull
                  ?.tunnel,
            ),
          ),
        );
        _releaseIfUnused(link);
      }
      return false;
    }
  }

  Future<void> _listenAgain(_OpenTunnel open) async {
    final server = open.server;
    final link = _links[open.tunnel.profileId];
    if (server == null || link == null || !_holds(link, open)) return;
    open.server = null;
    await server.close();
    if (_holds(link, open)) await _listen(link, open);
  }

  /// Takes what a program on this device sent to the port through to the
  /// machine.
  Future<void> _carry(_Link link, _OpenTunnel open, Socket socket) async {
    open.sockets.add(socket);
    try {
      final carrier = await _carrierSoon(link);
      if (carrier == null || !_holds(link, open)) return socket.destroy();
      final tunnel = open.tunnel;
      final SSHSocket channel;
      try {
        channel = await carrier.openForwardChannel(
          tunnel.remoteHost,
          tunnel.remotePort,
        );
      } on SSHChannelOpenError catch (error) {
        socket.destroy();
        _note(link, open, _channelProblem(error, tunnel));
        return;
      }
      if (!_holds(link, open)) {
        channel.destroy();
        return socket.destroy();
      }
      _note(link, open, null);
      await bridgeTunnel(socket, channel);
    } catch (_) {
      socket.destroy();
    } finally {
      open.sockets.remove(socket);
    }
  }

  /// Takes what the machine received on its port through to this device.
  Future<void> _deliver(
    _Link link,
    _OpenTunnel open,
    SSHSocket connection,
  ) async {
    final tunnel = open.tunnel;
    final Socket socket;
    try {
      socket = await Socket.connect(tunnel.localHost, tunnel.localPort);
    } catch (_) {
      connection.destroy();
      _note(link, open, t.tunnels.nothingAnswersHere(target: tunnel.target));
      return;
    }
    if (!_holds(link, open)) {
      connection.destroy();
      return socket.destroy();
    }
    open.sockets.add(socket);
    _note(link, open, null);
    try {
      await bridgeTunnel(socket, connection);
    } finally {
      open.sockets.remove(socket);
    }
  }

  Future<SshService?> _carrierSoon(_Link link) async {
    final carrier = link.carrier;
    if (carrier != null && carrier.isAlive) return carrier;
    if (carrier != null) _lost(link, carrier);
    return link.up.future.timeout(waitForLink, onTimeout: () => null);
  }

  /// Gives [link] a connection: an open session's where there is one, else
  /// its own.
  Future<void> _connect(_Link link) async {
    if (link.connecting || _disposed) return;
    link.retry?.cancel();
    link.retry = null;
    if (!link.isWanted) return;
    final borrowed = _sessions.liveServiceFor(link.profile.id);
    if (borrowed != null) {
      unawaited(borrowed.closed.then((_) => _lost(link, borrowed)));
      return _ride(link, borrowed);
    }

    final service = _serviceFactory();
    link
      ..connecting = true
      ..own = service
      ..unanswered = false
      ..typed.begin();
    try {
      await service.connect(
        link.profile,
        onHostKeyPrompt: _trustedOnce.answering(
          _hostKeyPrompt(link),
          tab: link.trustKey,
        ),
        onKeyboardInteractive: link.typed.answering(_signInPrompt(link)),
      );
      if (_disposed || !identical(link.own, service)) {
        await service.disconnect();
        return;
      }
      link.connecting = false;
      service
        ..onConnectionLost = (() => _lost(link, service))
        ..startHealthCheck(foreground: _foreground, resumable: true);
      if (service.connectedHost case final host?) {
        onReached?.call(link.profile.id, host);
      }
      await _ride(link, service);
    } catch (error) {
      unawaited(service.disconnect());
      if (!identical(link.own, service)) return;
      link
        ..connecting = false
        ..own = null;
      _connectFailed(link, error);
    }
  }

  /// Puts every tunnel of [link] on [carrier].
  Future<void> _ride(_Link link, SshService carrier) async {
    link
      ..carrier = carrier
      ..upFor = (Stopwatch()..start())
      ..wasUp = true
      ..mayAsk = false;
    if (!link.up.isCompleted) link.up.complete(carrier);
    await Future.wait([
      for (final open in link.tunnels.values.toList())
        if (open.report.isOn) _bringUp(link, open, carrier),
    ]);
  }

  /// Opens the port on the machine where the tunnel has one there, once for
  /// each [carrier]: two callers can get here for the same tunnel, and the
  /// server refuses a port it already opened.
  Future<void> _bringUp(
    _Link link,
    _OpenTunnel open,
    SshService carrier,
  ) async {
    if (identical(open.carrier, carrier)) return;
    open.carrier = carrier;
    bool current() => _holds(link, open) && identical(link.carrier, carrier);
    if (!open.tunnel.isLocal) {
      try {
        final listener = await carrier.listenOnServer(open.tunnel.remotePort);
        if (!current()) {
          await listener.cancel();
          return;
        }
        open.remote = listener;
        listener.connections.listen(
          (connection) => unawaited(_deliver(link, open, connection)),
          onError: (Object _) {},
        );
      } catch (error) {
        if (!current() || !carrier.isAlive) return;
        if (open.wasUp && error is RemoteForwardRefused) {
          return _askAgain(link, open, carrier);
        }
        _fail(
          open,
          TunnelReport(
            TunnelStatus.error,
            problem: error is RemoteForwardRefused
                ? t.tunnels.serverRefused(port: error.port)
                : error.toString().replaceFirst('Exception: ', ''),
          ),
        );
        return _releaseIfUnused(link);
      }
    }
    if (!current()) return;
    open
      ..wasUp = true
      ..refusals = 0;
    _report(open, const TunnelReport(TunnelStatus.active));
  }

  /// Asks for the port on the machine again after a pause. A server that has
  /// not noticed the last connection die still holds it for that one.
  void _askAgain(_Link link, _OpenTunnel open, SshService carrier) {
    _report(open, const TunnelReport(TunnelStatus.waiting));
    open.retry = Timer(_retryDelay(++open.refusals), () {
      if (!_holds(link, open) || !identical(open.carrier, carrier)) return;
      open.carrier = null;
      unawaited(_bringUp(link, open, carrier));
    });
  }

  void _connectFailed(_Link link, Object error) {
    link.mayAsk = false;
    if (!link.isWanted) return;
    final unanswered = link.unanswered;
    if (!unanswered && link.wasUp && !SshConnectException.isPermanent(error)) {
      return _retryLater(link);
    }
    link.typed.forget();
    final report = TunnelReport(
      TunnelStatus.error,
      problem: unanswered
          ? t.tunnels.needsSignIn
          : error is SshConnectException
          ? connectionErrorText(
              t,
              error.reason,
              link.profile.authMethod,
              fallback: error.message,
            )
          : error.toString(),
      needsSignIn: unanswered,
    );
    for (final open in link.tunnels.values.toList()) {
      if (open.report.isOn) _fail(open, report);
    }
    _releaseIfUnused(link);
  }

  /// The connection [carrier] is gone. Everything on it waits for the next.
  void _lost(_Link link, SshService carrier) {
    if (_disposed || !identical(link.carrier, carrier)) return;
    if (link.upFor.elapsed >= steadyAfter) link.attempt = 0;
    link.dropCarrier();
    for (final open in link.tunnels.values.toList()) {
      open.dropConnections();
      if (open.report.isOn) {
        _report(open, const TunnelReport(TunnelStatus.waiting));
      }
    }
    _onSessionsChanged();
    if (link.isWanted && link.carrier == null) {
      _retryLater(link, justLost: true);
    }
  }

  /// Connects again after a pause that grows with every attempt. A machine
  /// with a session open gives that one a head start: it reconnects by
  /// itself, and one sign-in is better than two.
  void _retryLater(_Link link, {bool justLost = false}) {
    link.retry?.cancel();
    final attempt = link.attempt++;
    final pause = justLost && _machineIsOpen(link.profile.id)
        ? sessionHeadStart
        : _retryDelay(attempt);
    link.retry = Timer(pause, () {
      unawaited(_connect(link));
    });
  }

  static Duration _retryDelay(int attempt) => Duration(
    seconds: attempt == 0 ? 0 : (1 << (attempt - 1).clamp(0, 5)).clamp(1, 30),
  );

  void _retryNow(_Link link) {
    if (link.carrier != null) return;
    link.attempt = 0;
    if (!link.connecting) unawaited(_connect(link));
  }

  /// Starts the pauses over, now that there is a reason to expect an answer.
  void _hurry() {
    for (final link in _links.values.toList()) {
      if (link.retry == null || link.connecting) continue;
      link.attempt = 0;
      _retryLater(link, justLost: true);
    }
  }

  void _probe() {
    for (final link in _links.values) {
      final own = link.own;
      if (own != null && identical(link.carrier, own)) {
        own.probeConnection(quick: true);
      }
    }
  }

  /// A session came, went or lost its connection.
  void _onSessionsChanged() {
    if (_disposed) return;
    _turnedOff.removeWhere((profileId, _) => !_machineIsOpen(profileId));
    for (final link in _links.values.toList()) {
      final profileId = link.profile.id;
      if (!_machineIsOpen(profileId)) {
        for (final open in link.tunnels.values.toList()) {
          if (open.withMachine || link.profile.isQuick) {
            stop(open.tunnel.id);
          }
        }
      }
      final carrier = link.carrier;
      if (carrier != null && !carrier.isAlive) {
        _lost(link, carrier);
        continue;
      }
      if (carrier != null || link.connecting) continue;
      if (_sessions.liveServiceFor(profileId) == null) continue;
      for (final open in link.tunnels.values.toList()) {
        if (open.report.needsSignIn) {
          unawaited(
            _open(
              open.tunnel,
              link.profile,
              withMachine: open.withMachine,
              mayAsk: false,
            ),
          );
        }
      }
      if (link.retry != null) _retryNow(link);
    }
  }

  bool _machineIsOpen(String profileId) => _sessions.tabs.any(
    (session) =>
        session.profile.id == profileId && _sessions.stripHoldsTab(session.id),
  );

  /// Lets the connection of [link] go once nothing uses it. What went wrong
  /// with a tunnel stays to be read.
  void _releaseIfUnused(_Link link) {
    if (link.isWanted) return;
    link.release();
    _trustedOnce.forget(link.trustKey);
    if (link.tunnels.isEmpty) _links.remove(link.profile.id);
  }

  void _fail(_OpenTunnel open, TunnelReport report) {
    open.close();
    _report(open, report);
  }

  void _note(_Link link, _OpenTunnel open, String? problem) {
    if (!_holds(link, open) || open.report.status != TunnelStatus.active) {
      return;
    }
    _report(open, TunnelReport(TunnelStatus.active, problem: problem));
  }

  void _report(_OpenTunnel open, TunnelReport report) {
    if (open.report == report) return;
    open.report = report;
    _changed();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// The machine's questions, put to the user only where the user is waiting
  /// for this very connection. One coming back by itself must not raise a
  /// dialog out of nowhere: it stops and says that it needs a sign-in.
  HostKeyPrompt? _hostKeyPrompt(_Link link) {
    final prompt = _sessions.hostKeyPrompt;
    if (prompt == null) return null;
    return (request) async {
      if (link.mayAsk) return prompt(request);
      link.unanswered = true;
      return HostKeyAnswer.refuse;
    };
  }

  KeyboardInteractivePrompt? _signInPrompt(_Link link) {
    final prompt = _sessions.keyboardInteractivePrompt;
    if (prompt == null) return null;
    return (request) async {
      if (link.mayAsk) return prompt(request);
      link.unanswered = true;
      return null;
    };
  }

  @override
  void dispose() {
    _disposed = true;
    _sessions.removeListener(_onSessionsChanged);
    for (final subscription in _networkSubscriptions) {
      unawaited(subscription.cancel());
    }
    for (final link in _links.values) {
      for (final open in link.tunnels.values) {
        open.close();
      }
      link.release();
    }
    _links.clear();
    super.dispose();
  }
}

/// The connection of one machine, and the tunnels on it.
class _Link {
  _Link(this.profile);

  SshProfile profile;
  final Map<String, _OpenTunnel> tunnels = {};
  final typed = TypedPasswords();

  /// The connection in use, a session's or [own].
  SshService? carrier;

  /// The one made for the tunnels alone, being connected included.
  SshService? own;

  /// Completes with the next [carrier].
  Completer<SshService?> up = Completer();
  bool connecting = false;

  /// Whether it has been up since it was last turned on, which is what makes
  /// a failure something to sit out.
  bool wasUp = false;

  /// Whether the user is waiting for this connection and can be asked.
  bool mayAsk = false;

  /// Whether a question came up that nobody was there to answer.
  bool unanswered = false;
  int attempt = 0;

  /// How long [carrier] has been up.
  Stopwatch upFor = Stopwatch();
  Timer? retry;

  String get trustKey => 'tunnels:${profile.id}';

  bool get isWanted => tunnels.values.any((open) => open.report.isOn);

  void dropCarrier() {
    if (identical(carrier, own)) {
      final service = own;
      own = null;
      unawaited(service?.disconnect());
    }
    carrier = null;
    if (up.isCompleted) up = Completer();
  }

  void release() {
    retry?.cancel();
    retry = null;
    final service = own;
    own = null;
    connecting = false;
    if (service != null) unawaited(service.disconnect());
    carrier = null;
    if (!up.isCompleted) up.complete(null);
    up = Completer();
    wasUp = false;
    mayAsk = false;
    attempt = 0;
    typed.forget();
  }
}

/// A tunnel that was turned on.
class _OpenTunnel {
  _OpenTunnel(this.tunnel, {required this.withMachine});

  Tunnel tunnel;

  /// Whether connecting to the machine turned it on, so that closing the
  /// machine turns it off.
  bool withMachine;
  TunnelReport report = const TunnelReport(TunnelStatus.starting);
  ServerSocket? server;
  RemoteListener? remote;
  final Set<Socket> sockets = {};

  /// The connection it was last put on.
  SshService? carrier;

  /// Whether it was up since it was turned on, and how often the machine has
  /// refused its port since.
  bool wasUp = false;
  int refusals = 0;
  Timer? retry;

  void dropConnections() {
    carrier = null;
    retry?.cancel();
    retry = null;
    final remote = this.remote;
    this.remote = null;
    if (remote != null) unawaited(remote.cancel());
    for (final socket in sockets.toList()) {
      socket.destroy();
    }
  }

  void close() {
    final server = this.server;
    this.server = null;
    if (server != null) unawaited(server.close());
    dropConnections();
  }
}

/// Why [port] could not be opened on this device: taken, by the tunnel named
/// [holder] where that is what has it, or not allowed. The codes are those of
/// Linux and Android, of Apple's systems, and of Windows.
@visibleForTesting
String portProblem(Object error, int port, {Tunnel? holder}) {
  const inUse = {98, 48, 10048};
  const notAllowed = {13, 10013};
  if (holder != null) {
    return switch (holder.name) {
      final name? => t.tunnels.portTaken(port: port, name: name),
      null => t.tunnels.portTakenByAnother(port: port),
    };
  }
  return switch (error) {
    SocketException(osError: OSError(:final errorCode))
        when inUse.contains(errorCode) =>
      t.tunnels.portInUse(port: port),
    SocketException(osError: OSError(:final errorCode))
        when notAllowed.contains(errorCode) =>
      t.tunnels.portNotAllowed(port: port),
    _ => error.toString(),
  };
}

/// Why the server did not pass a connection on. 1 is what a server that has
/// forwarding turned off answers.
String _channelProblem(SSHChannelOpenError error, Tunnel tunnel) =>
    error.code == 1
    ? t.tunnels.notAllowed
    : t.tunnels.nothingAnswers(target: tunnel.target);
