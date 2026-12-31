import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/models/tunnel.dart';
import 'package:termphin/providers/profiles_provider.dart';
import 'package:termphin/providers/tunnels_provider.dart';
import 'package:termphin/services/ssh/tunnel_manager.dart';
import 'package:termphin/services/storage/tunnel_storage.dart';

import '../support/fakes.dart';
import '../support/fixtures.dart';
import '../support/tunnel_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeProfileStorage profiles;
  late TunnelStorage storage;
  late FakeTunnelManager manager;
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
    container = ProviderContainer.test(
      overrides: [
        profileStorageProvider.overrideWithValue(profiles),
        tunnelStorageProvider.overrideWithValue(storage),
        tunnelManagerProvider.overrideWithValue(manager),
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

  test('a tunnel of a quick connection stays in memory', () async {
    await notifier().loaded;
    await notifier().save(tunnelFixture(profileId: '${kQuickProfilePrefix}1'));

    expect(container.read(quickTunnelsProvider).single.id, 'grafana');
    expect(ids(), ['db']);
    expect(await storage.loadTunnels(), hasLength(1));
    expect(manager.known, hasLength(2));

    await notifier().delete(['grafana']);
    expect(container.read(quickTunnelsProvider), isEmpty);
    expect(ids(), ['db']);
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
