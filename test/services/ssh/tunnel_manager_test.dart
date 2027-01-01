import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/models/known_host.dart';
import 'package:termphin/models/port_forwarding_rule.dart';
import 'package:termphin/models/tunnel.dart';
import 'package:termphin/providers/profiles_provider.dart';
import 'package:termphin/providers/ssh_session_manager_provider.dart';
import 'package:termphin/providers/tunnels_provider.dart';
import 'package:termphin/services/ssh/network_monitor.dart';
import 'package:termphin/services/ssh/ssh_prompts.dart';
import 'package:termphin/services/ssh/ssh_service.dart';
import 'package:termphin/services/ssh/ssh_session_manager.dart';
import 'package:termphin/services/ssh/tunnel_manager.dart';

import '../../support/fakes.dart';
import '../../support/fixtures.dart';
import '../../support/ssh_fakes.dart';

/// The tunnels' own ports are real ones on this computer; only the SSH side
/// is played.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  final machine = profileFixture(id: 'homelab');
  const unknownKey = HostKeyPromptRequest(
    host: 'homelab',
    port: 22,
    keyType: 'ssh-ed25519',
    fingerprint: 'SHA256:new',
    verdict: HostKeyVerdict.unknown,
  );
  late FakeSshBackend backend;
  late SshSessionManager sessions;
  late TunnelManager manager;
  late StreamController<List<ConnectivityResult>> network;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    backend = FakeSshBackend();
    sessions = SshSessionManager.test(
      remoteAgentService: FakeRemoteAgentService(backend),
      serviceFactory: backend.createService,
    );
    network = StreamController();
    final monitor = NetworkMonitor(
      changes: network.stream,
      probe: () async => [ConnectivityResult.wifi],
    );
    await monitor.init();
    addTearDown(monitor.dispose);
    manager = TunnelManager(
      sessions: sessions,
      serviceFactory: backend.createService,
      network: monitor,
      sessionHeadStart: const Duration(milliseconds: 300),
    );
  });

  tearDown(() {
    manager.dispose();
    sessions.dispose();
    unawaited(network.close());
  });

  Future<int> freePort() async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = server.port;
    await server.close();
    return port;
  }

  Future<Tunnel> local(
    String id, {
    int? port,
    bool startsWithMachine = false,
  }) async => Tunnel(
    id: id,
    profileId: machine.id,
    type: ForwardType.local,
    localPort: port ?? await freePort(),
    remoteHost: 'db.internal',
    remotePort: 5432,
    name: id,
    startsWithMachine: startsWithMachine,
    createdAt: DateTime(2026),
  );

  Tunnel remote(int localPort) => Tunnel(
    id: 'remote',
    profileId: machine.id,
    type: ForwardType.remote,
    localPort: localPort,
    remotePort: 8080,
    localHost: '127.0.0.1',
    createdAt: DateTime(2026),
  );

  Future<Socket> connect(Tunnel tunnel) =>
      Socket.connect(InternetAddress.loopbackIPv4, tunnel.localPort);

  Future<void> until(bool Function() met, String what) async {
    for (var i = 0; i < 300; i++) {
      if (met()) return;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('Never happened: $what');
  }

  Iterable<String> calls(String method) => backend.calls
      .where((call) => call.method == method)
      .map((call) => '${call.arguments}');

  TunnelStatus statusOf(Tunnel tunnel) => manager.reportOf(tunnel.id).status;

  Future<bool> refuses(Tunnel tunnel) async {
    try {
      (await connect(tunnel)).destroy();
      return false;
    } on SocketException {
      return true;
    }
  }

  test('carries bytes both ways without a session', () async {
    final tunnel = await local('db');
    await manager.start(tunnel, machine);
    expect(statusOf(tunnel), TunnelStatus.active);
    expect(sessions.tabs, isEmpty);

    final socket = await connect(tunnel);
    socket.add(utf8.encode('question'));
    await until(() => backend.channels.isNotEmpty, 'a channel');
    final channel = backend.channels.single;
    await until(() => channel.received.length == 8, 'the question');
    channel.answer('answer');

    expect(utf8.decode(await socket.first), 'answer');
    expect(calls('tunnelChannel').single, contains('db.internal'));
    socket.destroy();
  });

  test('tunnels of a machine share one connection', () async {
    final first = await local('one');
    final second = await local('two');
    await Future.wait([
      manager.start(first, machine),
      manager.start(second, machine),
    ]);

    expect(manager.activeCount, 2);
    expect(calls('connect'), hasLength(1));

    manager.stop(first.id);
    expect(backend.latestService.isAlive, isTrue);
    expect(await refuses(first), isTrue);

    manager.stop(second.id);
    await until(() => !backend.latestService.isAlive, 'the hang-up');
    expect(manager.activeCount, 0);
  });

  test('rides on the connection of an open session', () async {
    await sessions.startSession(machine, sessionId: 'tab');
    final tunnel = await local('db');
    await manager.start(tunnel, machine);

    expect(statusOf(tunnel), TunnelStatus.active);
    expect(calls('connect'), hasLength(1));

    manager.stop(tunnel.id);
    expect(backend.latestService.isAlive, isTrue);
  });

  test('closing the machine takes only the tunnels it started', () async {
    await sessions.startSession(machine, sessionId: 'tab');
    final withMachine = await local('auto', startsWithMachine: true);
    final byHand = await local('hand');
    await manager.machineConnected(machine, [withMachine, byHand]);
    expect(statusOf(withMachine), TunnelStatus.active);
    expect(statusOf(byHand), TunnelStatus.idle);
    await manager.start(byHand, machine);

    await sessions.stopSession('tab');

    expect(statusOf(withMachine), TunnelStatus.idle);
    await until(
      () => statusOf(byHand) == TunnelStatus.active,
      'a connection of its own',
    );
    expect(calls('connect'), hasLength(2));
  });

  test(
    'the password typed for the session serves its tunnels after it',
    () async {
      backend.unsavedPassword = 'secret';
      var asked = 0;
      sessions.keyboardInteractivePrompt = (_) async {
        asked++;
        return ['secret'];
      };
      await sessions.startSession(machine, sessionId: 'tab');
      final tunnel = await local('hand');
      await manager.start(tunnel, machine);

      await sessions.stopSession('tab');

      await until(() => calls('connect').length == 2, 'the next sign-in');
      await until(
        () => statusOf(tunnel) != TunnelStatus.waiting,
        'what came of it',
      );
      expect(statusOf(tunnel), TunnelStatus.active);
      expect(asked, 1);
    },
  );

  test('one turned on by hand outlives the machine it starts with', () async {
    await sessions.startSession(machine, sessionId: 'tab');
    final tunnel = await local('auto', startsWithMachine: true);
    await manager.machineConnected(machine, [tunnel]);
    await manager.start(tunnel, machine);

    await sessions.stopSession('tab');

    await until(() => statusOf(tunnel) == TunnelStatus.active, 'it back up');
  });

  test('one turned off stays off while the session reconnects', () async {
    await sessions.startSession(machine, sessionId: 'tab');
    final tunnel = await local('auto', startsWithMachine: true);
    await manager.machineConnected(machine, [tunnel]);
    manager.stop(tunnel.id);

    await manager.machineConnected(machine, [tunnel]);
    expect(statusOf(tunnel), TunnelStatus.idle);

    await sessions.stopSession('tab');
    await sessions.startSession(machine, sessionId: 'again');
    await manager.machineConnected(machine, [tunnel]);
    expect(statusOf(tunnel), TunnelStatus.active);
  });

  test('what connects during a reconnect waits for it', () async {
    final tunnel = await local('db');
    await manager.start(tunnel, machine);
    final gate = backend.connectGate = Completer<void>();
    await backend.latestService.drop();
    expect(statusOf(tunnel), TunnelStatus.waiting);

    final socket = await connect(tunnel);
    socket.add(utf8.encode('late'));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(backend.channels, isEmpty);

    gate.complete();
    await until(() => backend.channels.isNotEmpty, 'the channel');
    await until(
      () => utf8.decode(backend.channels.single.received) == 'late',
      'the bytes',
    );
    expect(statusOf(tunnel), TunnelStatus.active);
    socket.destroy();
  });

  test('goes back to the session that reconnects first', () async {
    await sessions.startSession(machine, sessionId: 'tab');
    final tunnel = await local('db');
    await manager.start(tunnel, machine);

    await backend.latestService.drop();
    await until(() => statusOf(tunnel) == TunnelStatus.waiting, 'the loss');
    sessions.markSessionDropped('tab');
    await sessions.startSession(machine, sessionId: 'tab', resume: true);

    await until(() => statusOf(tunnel) == TunnelStatus.active, 'it back up');
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(calls('connect'), hasLength(2));
  });

  test('a reconnect never asks out of nowhere', () async {
    var asked = 0;
    sessions.hostKeyPrompt = (_) async {
      asked++;
      return HostKeyAnswer.always;
    };
    final tunnel = await local('db');
    await manager.start(tunnel, machine);
    backend.unknownHostKey = unknownKey;

    await backend.latestService.drop();
    await until(() => manager.reportOf(tunnel.id).needsSignIn, 'the stop');
    expect(asked, 0);
    expect(statusOf(tunnel), TunnelStatus.error);
    expect(manager.reportOf(tunnel.id).problem, t.tunnels.needsSignIn);
    expect(await refuses(tunnel), isTrue);

    await manager.start(tunnel, machine);
    expect(asked, 1);
    expect(statusOf(tunnel), TunnelStatus.active);
  });

  test('a second tunnel turned on does not let a reconnect ask', () async {
    var asked = 0;
    sessions.hostKeyPrompt = (_) async {
      asked++;
      return HostKeyAnswer.always;
    };
    final first = await local('one');
    final second = await local('two');
    await manager.start(first, machine);
    await manager.start(second, machine);
    backend.unknownHostKey = unknownKey;

    await backend.latestService.drop();
    await until(() => manager.reportOf(first.id).needsSignIn, 'the stop');
    expect(asked, 0);
  });

  test('nor does an edit that arrives from another device', () async {
    var asked = 0;
    sessions.hostKeyPrompt = (_) async {
      asked++;
      return HostKeyAnswer.always;
    };
    final tunnel = await local('db');
    await manager.start(tunnel, machine);
    final moved = await local('db');
    manager.update([moved], [machine]);
    await until(() => statusOf(moved) == TunnelStatus.active, 'the new port');
    expect(calls('connect'), hasLength(1));
    expect(await refuses(tunnel), isTrue);

    backend.unknownHostKey = unknownKey;
    final elsewhere = Tunnel.fromJson(moved.toJson()..['profileId'] = 'other');
    manager.update([elsewhere], [machine, profileFixture(id: 'other')]);
    await until(() => manager.reportOf('db').needsSignIn, 'the stop');
    expect(asked, 0);
  });

  test('two ports on the machine are each asked for once', () async {
    await sessions.startSession(machine, sessionId: 'tab');
    Tunnel onServer(String id, int port) => Tunnel(
      id: id,
      profileId: machine.id,
      type: ForwardType.remote,
      localPort: 3000,
      remotePort: port,
      startsWithMachine: true,
      createdAt: DateTime(2026),
    );
    final first = onServer('a', 8080);
    final second = onServer('b', 8081);
    await manager.machineConnected(machine, [first, second]);

    expect(calls('serverListen'), hasLength(2));
    expect(statusOf(first), TunnelStatus.active);
    expect(statusOf(second), TunnelStatus.active);
  });

  test('a port the server still holds for the old connection is asked for '
      'again', () async {
    final tunnel = remote(3000);
    await manager.start(tunnel, machine);
    backend.serverListenError = const RemoteForwardRefused(8080);
    await backend.latestService.drop();
    await until(() => calls('serverListen').length == 2, 'the refusal');
    await pumpEventQueue();
    expect(statusOf(tunnel), TunnelStatus.waiting);

    backend.serverListenError = null;
    await until(() => statusOf(tunnel) == TunnelStatus.active, 'it back up');
  });

  test(
    'a server that hangs up at once is not dialled without a pause',
    () async {
      final tunnel = await local('db');
      await manager.start(tunnel, machine);
      for (var i = 0; i < 2; i++) {
        await until(() => statusOf(tunnel) == TunnelStatus.active, 'it up');
        await backend.latestService.drop();
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(calls('connect'), hasLength(2));
      expect(statusOf(tunnel), TunnelStatus.waiting);
    },
  );

  test(
    'one the session alone has goes with it, without a new sign-in',
    () async {
      final profiles = FakeProfileStorage([machine]);
      final container = ProviderContainer.test(
        overrides: [
          profileStorageProvider.overrideWithValue(profiles),
          tunnelStorageProvider.overrideWithValue(FakeTunnelStorage()),
          tunnelManagerProvider.overrideWithValue(manager),
          sshSessionManagerProvider.overrideWithValue(sessions),
        ],
      );
      await container.read(tunnelsProvider.notifier).loaded;
      await sessions.startSession(machine, sessionId: 'tab');
      final tunnel = await local('db');
      container.read(sessionTunnelsProvider.notifier).put(tunnel);
      await manager.start(tunnel, machine);
      expect(statusOf(tunnel), TunnelStatus.active);

      await sessions.stopSession('tab');
      expect(statusOf(tunnel), TunnelStatus.idle);
      expect(await refuses(tunnel), isTrue);
      expect(calls('connect'), hasLength(1));
    },
  );

  test('a first connection that fails is not tried again', () async {
    backend.connectError = const SshConnectException(
      SshFailureReason.hostUnreachable,
      'Host unreachable',
    );
    final tunnel = await local('db');
    await manager.start(tunnel, machine);

    expect(statusOf(tunnel), TunnelStatus.error);
    expect(
      manager.reportOf(tunnel.id).problem,
      t.connection.errors.hostUnreachable,
    );
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(calls('connect'), hasLength(1));
    expect(await refuses(tunnel), isTrue);
  });

  test('keeps trying once it has been up, sooner when online again', () async {
    final tunnel = await local('db');
    await manager.start(tunnel, machine);
    network.add([ConnectivityResult.none]);
    backend.connectError = const SshConnectException(
      SshFailureReason.hostUnreachable,
      'Host unreachable',
    );
    await backend.latestService.drop();
    await until(() => calls('connect').length == 2, 'the first retry');
    expect(statusOf(tunnel), TunnelStatus.waiting);

    backend.connectError = null;
    await until(() => statusOf(tunnel) == TunnelStatus.active, 'it back up');
  });

  test('says why a port could not be opened', () {
    SocketException failure(int code) =>
        SocketException('bind', osError: OSError('', code));

    for (final code in [98, 48, 10048]) {
      expect(portProblem(failure(code), 8080), t.tunnels.portInUse(port: 8080));
    }
    for (final code in [13, 10013]) {
      expect(
        portProblem(failure(code), 80),
        t.tunnels.portNotAllowed(port: 80),
      );
    }
  });

  test('an unnamed tunnel that has the port gives no address away', () {
    expect(
      portProblem(
        const SocketException('bind'),
        3000,
        holder: Tunnel(
          id: 'x',
          profileId: 'p',
          type: ForwardType.local,
          localPort: 3000,
          remoteHost: 'db.internal',
          remotePort: 5432,
          createdAt: DateTime(2026),
        ),
      ),
      t.tunnels.portTakenByAnother(port: 3000),
    );
  });

  test('names the tunnel that has the port', () async {
    final first = await local('first');
    final second = await local('second', port: first.localPort);
    await manager.start(first, machine);
    await manager.start(second, machine);
    expect(
      manager.reportOf(second.id).problem,
      t.tunnels.portTaken(port: first.localPort, name: 'first'),
    );
    expect(statusOf(first), TunnelStatus.active);
  });

  test('says why nothing came through, until something does', () async {
    final tunnel = await local('db');
    await manager.start(tunnel, machine);

    backend.channelError = SSHChannelOpenError(2, 'refused');
    // ignore: close_sinks - the manager closes it from its side
    final refused = await connect(tunnel);
    unawaited(refused.drain<void>().catchError((Object _) {}));
    await until(
      () => manager.reportOf(tunnel.id).problem != null,
      'the problem',
    );
    expect(statusOf(tunnel), TunnelStatus.active);
    expect(
      manager.reportOf(tunnel.id).problem,
      t.tunnels.nothingAnswers(target: 'db.internal:5432'),
    );

    backend.channelError = SSHChannelOpenError(1, 'prohibited');
    // ignore: close_sinks - the manager closes it from its side
    final prohibited = await connect(tunnel);
    unawaited(prohibited.drain<void>().catchError((Object _) {}));
    await until(
      () => manager.reportOf(tunnel.id).problem == t.tunnels.notAllowed,
      'the other problem',
    );

    backend.channelError = null;
    final socket = await connect(tunnel);
    await until(
      () => manager.reportOf(tunnel.id).problem == null,
      'the all-clear',
    );
    socket.destroy();
  });

  test('a server port leads to this device, also after a reconnect', () async {
    final service = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(service.close);
    final heard = <String>[];
    service.listen(
      (socket) => socket.listen((data) => heard.add(utf8.decode(data))),
    );
    final tunnel = remote(service.port);
    await manager.start(tunnel, machine);
    expect(statusOf(tunnel), TunnelStatus.active);

    final caller = FakeSshSocket();
    backend.serverPorts[8080]!.add(caller);
    caller.answer('hello');
    await until(() => heard.contains('hello'), 'the caller');

    await backend.latestService.drop();
    await until(() => calls('serverListen').length == 2, 'the port again');
    await until(() => statusOf(tunnel) == TunnelStatus.active, 'it back up');

    manager.stop(tunnel.id);
    expect(calls('serverUnlisten'), isNotEmpty);
  });

  test('a server port that is refused is an error', () async {
    backend.serverListenError = const RemoteForwardRefused(8080);
    final tunnel = remote(3000);
    await manager.start(tunnel, machine);

    expect(statusOf(tunnel), TunnelStatus.error);
    expect(
      manager.reportOf(tunnel.id).problem,
      t.tunnels.serverRefused(port: 8080),
    );
  });

  test('follows what is saved', () async {
    final tunnel = await local('db');
    await manager.start(tunnel, machine);

    manager.update([tunnel.copyWith(name: 'renamed')], [machine]);
    expect(statusOf(tunnel), TunnelStatus.active);

    final moved = await local('db');
    manager.update([moved], [machine]);
    await until(() => statusOf(moved) == TunnelStatus.active, 'the new port');
    expect(await refuses(tunnel), isTrue);
    expect(await refuses(moved), isFalse);

    manager.update(const [], [machine]);
    expect(statusOf(moved), TunnelStatus.idle);
    expect(await refuses(moved), isTrue);
  });

  test('turning it off while it connects leaves nothing behind', () async {
    final gate = backend.connectGate = Completer<void>();
    final tunnel = await local('db');
    final started = manager.start(tunnel, machine);
    await until(() => calls('connect').isNotEmpty, 'the connect');
    expect(statusOf(tunnel), TunnelStatus.starting);

    manager.stop(tunnel.id);
    gate.complete();
    await started;

    expect(statusOf(tunnel), TunnelStatus.idle);
    expect(backend.latestService.isAlive, isFalse);
    expect(await refuses(tunnel), isTrue);
  });
}
