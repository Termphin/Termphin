import 'dart:async';
import 'dart:convert';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/services.dart';

import 'package:termphin/models/remote_agent_status.dart';
import 'package:termphin/models/remote_shell.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/services/ssh/remote_agent_service.dart';
import 'package:termphin/services/ssh/ssh_prompts.dart';
import 'package:termphin/services/ssh/ssh_service.dart';

class FakeSshBackend {
  /// The agent master version the fake announces on attach, as one from
  /// 0.16.0 on does; null plays a master too old to say.
  String? masterVersion = '0.16.0';

  /// Whether an attach without a replay still gets the master's version
  /// marker first, as a real master sends it; off, such an attach gets no
  /// output at all, the moment before the master has spoken.
  bool markerWithoutReplay = false;

  final List<MethodCall> calls = [];
  final List<FakeSshService> services = [];

  /// The key a server nobody knows yet presents, asked about on every connect.
  HostKeyPromptRequest? unknownHostKey;

  /// The login password the machine has no saved one for, asked for on every
  /// connect.
  String? unsavedPassword;
  Object? connectError;

  /// Every connect: who signed in, and whether the server could have asked
  /// the user something.
  final List<({SshProfile profile, bool asks})> signIns = [];

  /// What the connect of one profile fails with, null to let it in.
  Object? Function(SshProfile profile)? connectErrorFor;

  /// Which candidate address the fake transport reports having reached, when
  /// a test needs one other than the profile's first.
  String? reachedHost;
  Object? execError;

  /// Answers an exec in place of the default bytes, unless it says null.
  Uint8List? Function(String command)? execAnswer;

  /// What every channel through the server fails to open with.
  Object? channelError;

  /// The channels opened through the server, oldest first.
  final List<FakeSshSocket> channels = [];

  /// What the server answers instead of listening on a port.
  Object? serverListenError;

  /// What connects to the ports the server listens on.
  final Map<int, StreamController<SSHSocket>> serverPorts = {};
  Completer<void>? connectGate;

  /// Holds only the connects to these hosts.
  final Map<String, Completer<void>> connectGateByHost = {};
  Completer<void> connectCalled = Completer<void>();
  List<String> connectionMessages = const [];
  RemoteShellType remoteShellType = RemoteShellType.unix;
  String remoteSessionList = '';
  String remoteVersion = 'SSH-2.0-OpenSSH_9.6';

  /// Answers `runWithResult` in place of the default clean exit - a hold to
  /// stall a command, a throw to fail it.
  Future<SSHRunResult> Function(String command)? runWithResult;

  /// What the agent writes as a shell attaches with [command], in place of
  /// the bare end-of-replay marker a `--replay` attach gets by default.
  List<int> Function(String command)? attachOutput;

  SshService createService() {
    final service = FakeSshService(this);
    services.add(service);
    return service;
  }

  FakeSshService get latestService => services.last;
}

class FakeSshService extends SshService {
  FakeSshService(this.backend) : fakeClient = FakeSshClient(backend);

  final FakeSshBackend backend;
  final FakeSshClient fakeClient;
  final StreamController<Uint8List> _output =
      StreamController<Uint8List>.broadcast();
  final FakeSshSession fakeSession = FakeSshSession();
  bool connected = false;
  bool _reaching = false;
  final _hungUp = Completer<void>();

  /// Plays a user who has been asked something during the connect.
  bool asked = false;

  @override
  bool get isReaching => _reaching && !asked && !_hungUp.isCompleted;

  @override
  Stream<Uint8List> get output => _output.stream;

  @override
  SSHClient get client => fakeClient;

  @override
  bool get isAlive => connected && !fakeClient.isClosed;

  @override
  Future<void> connect(
    SshProfile profile, {
    void Function(String message)? onAuthMessage,
    void Function(String message)? onConnectionLog,
    HostKeyPrompt? onHostKeyPrompt,
    KeyboardInteractivePrompt? onKeyboardInteractive,
    int jumpDepth = 0,
  }) async {
    backend.calls.add(
      MethodCall('connect', {
        'host': profile.host,
        'port': profile.port,
        'username': profile.username,
      }),
    );
    backend.signIns.add((
      profile: profile,
      asks: onKeyboardInteractive != null,
    ));
    if (!backend.connectCalled.isCompleted) {
      backend.connectCalled.complete();
    }
    for (final message in backend.connectionMessages) {
      onAuthMessage?.call(message);
    }
    final gate = backend.connectGateByHost[profile.host] ?? backend.connectGate;
    if (gate != null) {
      _reaching = true;
      try {
        await Future.any([gate.future, _hungUp.future]);
      } finally {
        _reaching = false;
      }
    }
    if (_hungUp.isCompleted) {
      throw const SshConnectException(
        SshFailureReason.unknown,
        'Connection cancelled.',
      );
    }
    final key = backend.unknownHostKey;
    if (key != null &&
        (await onHostKeyPrompt?.call(key) ?? HostKeyAnswer.refuse) ==
            HostKeyAnswer.refuse) {
      throw const SshConnectException(
        SshFailureReason.hostKeyRejected,
        'Host key not accepted.',
      );
    }
    if (backend.unsavedPassword case final password?) {
      final answers = await onKeyboardInteractive?.call(
        const KeyboardInteractiveRequest(
          name: '',
          instruction: '',
          questions: [
            KeyboardInteractiveQuestion(prompt: 'Password', echo: false),
          ],
          byApp: true,
        ).from(profile),
      );
      if (answers?.single != password) {
        throw const SshConnectException(
          SshFailureReason.authFailed,
          'Wrong password.',
        );
      }
    }
    final error =
        backend.connectErrorFor?.call(profile) ?? backend.connectError;
    if (error != null) throw error;
    connectedHost = backend.reachedHost ?? profile.connectionCandidates.first;
    connected = true;
  }

  @override
  Future<RemoteShellType> detectRemoteShell() async => backend.remoteShellType;

  @override
  Future<SSHSession> startShell({
    int width = 80,
    int height = 24,
    String? command,
  }) async {
    backend.calls.add(
      MethodCall('startShell', {
        'width': width,
        'height': height,
        'command': command,
      }),
    );
    final scripted = backend.attachOutput;
    if (scripted != null && command != null) {
      emit(scripted(command));
    } else if (command?.contains(' --replay ') ?? false) {
      final master = backend.masterVersion;
      emit(
        utf8.encode(
          '${master == null ? '' : '\x1b]5384;termphin-master;$master\x07'}'
          '\x1b]5380;termphin-replay-end\x07',
        ),
      );
    } else if (backend.markerWithoutReplay &&
        (command?.contains(' attach ') ?? false)) {
      final master = backend.masterVersion;
      if (master != null) {
        emit(utf8.encode('\x1b]5384;termphin-master;$master\x07'));
      }
    }
    return fakeSession;
  }

  void emit(List<int> bytes) {
    if (!_output.isClosed) _output.add(Uint8List.fromList(bytes));
  }

  @override
  void write(Uint8List data) {
    backend.calls.add(MethodCall('write', {'data': Uint8List.fromList(data)}));
  }

  /// Receipts asked for and not yet answered, oldest first.
  final receipts = <Completer<void>>[];

  @override
  Future<void> confirmReceipt() {
    final receipt = Completer<void>();
    receipts.add(receipt);
    return receipt.future;
  }

  @override
  void resizeTerminal(int width, int height) {
    backend.calls.add(MethodCall('resize', {'width': width, 'height': height}));
  }

  @override
  Future<void> get closed => fakeClient.done;

  @override
  Future<SSHSocket> openForwardChannel(String host, int port) async {
    backend.calls.add(
      MethodCall('tunnelChannel', {'host': host, 'port': port}),
    );
    final error = backend.channelError;
    if (error != null) throw error;
    final channel = FakeSshSocket();
    backend.channels.add(channel);
    return channel;
  }

  @override
  Future<RemoteListener> listenOnServer(int port) async {
    backend.calls.add(MethodCall('serverListen', {'port': port}));
    final error = backend.serverListenError;
    if (error != null) throw error;
    // ignore: close_sinks - fake in-memory sink closed in tests
    final connections = StreamController<SSHSocket>();
    backend.serverPorts[port] = connections;
    return RemoteListener(connections.stream, () async {
      backend.calls.add(MethodCall('serverUnlisten', {'port': port}));
    });
  }

  /// Plays a transport that died on its own.
  Future<void> drop() async {
    connected = false;
    await fakeClient.close();
    onConnectionLost?.call();
  }

  /// What the last health check was started with, null before one was.
  bool? healthCheckResumable;
  int probes = 0;
  bool? lastProbeQuick;

  @override
  void startHealthCheck({bool foreground = true, bool resumable = false}) {
    healthCheckResumable = resumable;
  }

  @override
  void probeConnection({bool quick = false}) {
    probes++;
    lastProbeQuick = quick;
  }

  int latencyMeasurements = 0;

  @override
  void measureLatency() => latencyMeasurements++;

  @override
  void stopHealthCheck() {}

  @override
  Future<void> disconnect() async {
    if (!_hungUp.isCompleted) _hungUp.complete();
    if (!connected && fakeClient.isClosed) return;
    backend.calls.add(const MethodCall('disconnect'));
    connected = false;
    await fakeClient.close();
    fakeSession.close();
    if (!_output.isClosed) await _output.close();
  }
}

class FakeSshClient implements SSHClient {
  FakeSshClient(this.backend);

  final FakeSshBackend backend;
  bool _closed = false;
  final _done = Completer<void>();

  @override
  Future<void> get done => _done.future;

  @override
  bool get isClosed => _closed;

  @override
  String? get remoteVersion => backend.remoteVersion;

  @override
  Future<Uint8List> run(
    String command, {
    bool runInPty = false,
    bool stdout = true,
    bool stderr = true,
    Map<String, String>? environment,
  }) async {
    backend.calls.add(MethodCall('exec', {'command': command}));
    final error = backend.execError;
    if (error != null) throw error;
    if (backend.execAnswer?.call(command) case final answer?) return answer;
    if (command.contains(' list')) {
      return Uint8List.fromList(utf8.encode(backend.remoteSessionList));
    }
    return Uint8List.fromList([7, 8]);
  }

  @override
  Future<SSHRunResult> runWithResult(
    String command, {
    bool runInPty = false,
    bool stdout = true,
    bool stderr = true,
    Map<String, String>? environment,
  }) async {
    backend.calls.add(MethodCall('runWithResult', {'command': command}));
    final answer = backend.runWithResult;
    if (answer != null) return answer(command);
    return SSHRunResult(
      output: Uint8List(0),
      stdout: Uint8List(0),
      stderr: Uint8List(0),
      exitCode: 0,
      exitSignal: null,
    );
  }

  @override
  Future<void> close() async {
    _closed = true;
    if (!_done.isCompleted) _done.complete();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// One connection through a tunnel: [received] is what came in from this
/// side, and [answer] is the far end talking.
class FakeSshSocket implements SSHSocket {
  final _incoming = StreamController<Uint8List>();
  // ignore: close_sinks - fake in-memory sink closed in tests
  final _outgoing = StreamController<List<int>>();
  final _done = Completer<void>();
  final received = <int>[];
  bool destroyed = false;

  FakeSshSocket() {
    _outgoing.stream.listen(received.addAll);
  }

  void answer(String text) => _incoming.add(utf8.encode(text));

  @override
  Stream<Uint8List> get stream => _incoming.stream;

  @override
  StreamSink<List<int>> get sink => _outgoing.sink;

  @override
  Future<void> get done => _done.future;

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async => destroy();

  @override
  void destroy() {
    destroyed = true;
    if (!_done.isCompleted) _done.complete();
    if (!_incoming.isClosed) unawaited(_incoming.close());
  }
}

class FakeSshSession implements SSHSession {
  final Completer<void> _done = Completer<void>();

  /// Set to make [close] throw, the way dartssh2's own session does when
  /// the transport underneath it is already gone.
  Object? closeError;

  int? _exitCode;

  @override
  Future<void> get done => _done.future;

  @override
  int? get exitCode => _exitCode;

  @override
  SSHSessionExitSignal? get exitSignal => null;

  /// The server reporting the command's exit status, then closing the
  /// channel: what a shell does after `exit`, over a connection still up.
  void exit(int code) {
    _exitCode = code;
    if (!_done.isCompleted) _done.complete();
  }

  @override
  void close() {
    final error = closeError;
    if (error != null) throw error;
    if (!_done.isCompleted) _done.complete();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeRemoteAgentService extends RemoteAgentService {
  FakeRemoteAgentService(this.backend);

  final FakeSshBackend backend;
  RemoteAgentState state = RemoteAgentState.current;
  String remoteSha256 = 'a' * 64;
  bool supported = true;
  String remoteVersion = '0.0.9';
  String? operatingSystem;

  DartRemoteAgentStatus get status => DartRemoteAgentStatus(
    home: supported ? '/home/test' : null,
    binaryPath: supported
        ? '/home/test/.local/lib/termphin/termphin-agent'
        : null,
    publicStatus: RemoteAgentStatus(
      state: supported ? state : RemoteAgentState.unsupported,
      supported: supported,
      architecture: 'x86_64',
      bundledVersion: '0.1.0',
      bundledSha256: 'a' * 64,
      bundledProtocol: 1,
      remoteVersion: remoteVersion,
      remoteSha256: remoteSha256,
      remoteProtocol: 1,
      operatingSystem: operatingSystem,
    ),
  );

  @override
  Future<DartRemoteAgentStatus> probe(SSHClient client) async {
    backend.calls.add(const MethodCall('probeAgent'));
    return status;
  }

  @override
  Future<DartRemoteAgentStatus> ensureForAttach(
    SSHClient client, {
    DartRemoteAgentStatus? probed,
  }) async {
    backend.calls.add(const MethodCall('ensureAgent'));
    return status;
  }

  @override
  Future<DartRemoteAgentStatus> install(
    SSHClient client, {
    DartRemoteAgentStatus? current,
  }) async {
    backend.calls.add(const MethodCall('installAgent'));
    state = RemoteAgentState.current;
    remoteSha256 = 'a' * 64;
    return status;
  }
}
