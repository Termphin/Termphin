import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/models/tunnel.dart';
import 'package:termphin/providers/profiles_provider.dart';
import 'package:termphin/providers/ssh_session_manager_provider.dart';
import 'package:termphin/providers/tunnels_provider.dart';
import 'package:termphin/services/ssh/ssh_session_manager.dart';
import 'package:termphin/services/ssh/tunnel_manager.dart';
import 'package:termphin/services/storage/tunnel_storage.dart';

import '../support/fakes.dart';
import '../support/fixtures.dart';
import '../support/ssh_fakes.dart';
import '../support/tunnel_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeProfileStorage profiles;
  late TunnelStorage storage;
  late FakeTunnelManager manager;
  late SshSessionManager sessions;
  late ProviderContainer container;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    profiles = FakeProfileStorage([
      profileFixture(
        id: 'nas',
        portForwardings: [forwardingRuleFixture(id: 'db')],
      ),
    ]);
    storage = TunnelStorage(profiles: profiles);
    manager = FakeTunnelManager();
    final backend = FakeSshBackend();
    sessions = SshSessionManager.test(
      remoteAgentService: FakeRemoteAgentService(backend),
      serviceFactory: backend.createService,
    );
    addTearDown(sessions.dispose);
    container = ProviderContainer.test(
      overrides: [
        profileStorageProvider.overrideWithValue(profiles),
        tunnelStorageProvider.overrideWithValue(storage),
        tunnelManagerProvider.overrideWithValue(manager),
        sshSessionManagerProvider.overrideWithValue(sessions),
      ],
    );
  });

  TunnelsNotifier notifier() => container.read(tunnelsProvider.notifier);

  List<String> ids() => [
    for (final tunnel in container.read(tunnelsProvider)) tunnel.id,
  ];

  List<String> rules() => [
    for (final rule in container.read(profilesProvider).single.portForwardings)
      rule.id,
  ];

  test('the tunnels machines had come out in the list by themselves', () async {
    await notifier().loaded;
    expect(ids(), ['db']);
    expect([for (final tunnel in manager.known) tunnel.id], ['db']);
  });

  test('starting with the machine is written into the machine, for an older '
      'app to find', () async {
    await notifier().loaded;
    await notifier().save(
      tunnelFixture(profileId: 'nas', startsWithMachine: true),
    );
    expect(rules(), unorderedEquals(['db', 'grafana']));

    await notifier().delete(['db', 'grafana']);
    expect(ids(), isEmpty);
    expect(rules(), isEmpty);
  });

  test('a change to the machine from another device arrives', () async {
    await notifier().loaded;
    profiles.profiles = [
      profiles.profiles.single.copyWith(
        portForwardings: [
          forwardingRuleFixture(id: 'db'),
          forwardingRuleFixture(id: 'new'),
        ],
      ),
    ];
    await container.read(profilesProvider.notifier).loadProfiles();
    await pumpEventQueue();
    expect(ids(), containsAll(['db', 'new']));
  });

  test('connecting to a machine turns on what starts with it', () async {
    await notifier().loaded;
    await notifier().save(tunnelFixture(profileId: 'nas'));
    await notifier().machineConnected(profiles.profiles.single);
    expect(manager.calls, ['+db']);
  });

  test('counts what is on for one machine', () async {
    await notifier().loaded;
    await notifier().save(tunnelFixture(profileId: 'nas'));
    final count = container.listen(activeTunnelCountProvider('nas'), (_, _) {});
    expect(count.read(), 0);

    manager.report('db', const TunnelReport(TunnelStatus.active));
    manager.report('grafana', const TunnelReport(TunnelStatus.waiting));
    expect(count.read(), 1);
    expect(container.read(activeTunnelCountProvider('vps')), 0);
  });

  group('a tunnel of an open session', () {
    List<String> ofSessions() => [
      for (final tunnel in container.read(sessionTunnelsProvider)) tunnel.id,
    ];
    List<String> known() => [for (final tunnel in manager.known) tunnel.id];

    test('is not saved, and goes when the last one closes', () async {
      await notifier().loaded;
      final machine = profiles.profiles.single;
      await sessions.startSession(machine, sessionId: 'one');
      await sessions.startSession(machine, sessionId: 'two');
      container
          .read(sessionTunnelsProvider.notifier)
          .put(tunnelFixture(profileId: 'nas'));
      expect(ids(), ['db']);
      expect(await storage.loadTunnels(), hasLength(1));
      expect(known(), unorderedEquals(['db', 'grafana']));

      await sessions.stopSession('one');
      expect(ofSessions(), ['grafana']);
      await sessions.stopSession('two');
      expect(ofSessions(), isEmpty);
      expect(known(), ['db']);
    });

    test('stays once it is kept, never off in between', () async {
      await notifier().loaded;
      await sessions.startSession(profiles.profiles.single, sessionId: 'one');
      final tunnel = tunnelFixture(profileId: 'nas');
      container.read(sessionTunnelsProvider.notifier).put(tunnel);
      final everKnown = <bool>[];
      container.listen(
        allTunnelsProvider,
        (_, next) => everKnown.add(
          next.where((other) => other.id == 'grafana').length == 1 &&
              known().contains('grafana'),
        ),
      );

      await notifier().keep(tunnel);
      await pumpEventQueue();
      expect(ids(), unorderedEquals(['db', 'grafana']));
      expect(ofSessions(), isEmpty);
      expect(everKnown, everyElement(isTrue));

      await sessions.stopSession('one');
      expect(known(), unorderedEquals(['db', 'grafana']));
    });
  });

  test('moving to a group is a change that syncs', () async {
    await notifier().loaded;
    final before = container.read(tunnelsProvider).single;
    await notifier().moveToGroup(['db'], 'Web');
    final after = container.read(tunnelsProvider).single;
    expect(after.group, 'Web');
    expect(after.updatedAt.isAfter(before.updatedAt), isTrue);
  });
}
