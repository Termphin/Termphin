import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/models/port_forwarding_rule.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/services/storage/group_storage.dart';
import 'package:termphin/services/storage/profile_storage.dart';
import 'package:termphin/services/storage/tunnel_storage.dart';
import 'package:termphin/services/sync/storage_sync_local.dart';
import 'package:termphin/services/sync/sync_engine.dart';

import '../../support/fake_master_key_store.dart';
import '../../support/fixtures.dart';
import '../../support/secure_storage_channel.dart';

void main() {
  late ProfileStorage profiles;
  late TunnelStorage storage;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    mockSecureStorage();
    profiles = ProfileStorage(cipher: cipherFixture());
    storage = TunnelStorage(profiles: profiles);
  });

  SshProfile machine({
    String id = 'nas',
    String group = 'Home',
    List<PortForwardingRule> rules = const [],
  }) => profileFixture(id: id, group: group, portForwardings: rules);

  Future<List<PortForwardingRule>> rulesOf(String id) async =>
      (await profiles.loadProfiles())
          .singleWhere((profile) => profile.id == id)
          .portForwardings;

  Future<List<String>> stored() async => [
    for (final tunnel in await storage.loadTunnels()) tunnel.encode(),
  ];

  /// What an app that knows only the machine's own list does with it.
  Future<void> olderAppSets(String id, List<PortForwardingRule> rules) async {
    final profile = (await profiles.loadProfiles()).singleWhere(
      (profile) => profile.id == id,
    );
    await profiles.updateProfile(
      profile.copyWith(portForwardings: rules, updatedAt: DateTime(2026, 6)),
    );
  }

  group('moving out of the machine', () {
    test('a rule becomes a tunnel in the group of its machine', () async {
      final rule = forwardingRuleFixture();
      await profiles.addProfile(machine(rules: [rule]));

      expect(await storage.reconcile(), isFalse);

      final tunnel = (await storage.loadTunnels()).single;
      expect(tunnel.id, rule.id);
      expect(tunnel.profileId, 'nas');
      expect(tunnel.group, 'Home');
      expect(tunnel.name, rule.name);
      expect(tunnel.localPort, rule.localPort);
      expect(tunnel.remotePort, rule.remotePort);
      expect(tunnel.startsWithMachine, isTrue);
      expect(tunnel.updatedAt, rule.createdAt);
    });

    test('the machine keeps its list for an older app', () async {
      final rule = forwardingRuleFixture();
      await profiles.addProfile(machine(rules: [rule]));
      await storage.reconcile();

      expect((await rulesOf('nas')).single.toJson(), rule.toJson());
    });

    test('a second time changes nothing', () async {
      await profiles.addProfile(machine(rules: [forwardingRuleFixture()]));
      await storage.reconcile();
      final before = await stored();

      expect(await storage.reconcile(), isFalse);
      expect(await stored(), before);
    });

    test('two devices end up with the same records', () async {
      final rules = [
        forwardingRuleFixture(id: 'b'),
        forwardingRuleFixture(id: 'a'),
      ];
      await profiles.addProfile(machine(rules: rules));
      await storage.reconcile();
      final first = await stored();

      SharedPreferences.setMockInitialValues({});
      SharedPreferences.resetStatic();
      await profiles.addProfile(machine(rules: rules.reversed.toList()));
      await storage.reconcile();

      expect((await stored()).toSet(), first.toSet());
      expect([for (final rule in await rulesOf('nas')) rule.id], ['a', 'b']);
    });

    test('a duplicated machine gets tunnels of its own', () async {
      final rule = forwardingRuleFixture();
      await profiles.addProfile(machine(rules: [rule]));
      await profiles.addProfile(machine(id: 'copy', rules: [rule]));
      await storage.reconcile();

      final tunnels = await storage.loadTunnels();
      expect(tunnels.map((tunnel) => tunnel.id).toSet(), hasLength(2));
      expect(tunnels.map((tunnel) => tunnel.profileId).toSet(), {
        'nas',
        'copy',
      });
      final before = await stored();
      expect(await storage.reconcile(), isFalse);
      expect(await stored(), before);
    });
  });

  group('beside an older app', () {
    setUp(() async {
      await profiles.addProfile(machine(rules: [forwardingRuleFixture()]));
      await storage.reconcile();
    });

    test('a rule it adds becomes a tunnel', () async {
      await olderAppSets('nas', [
        forwardingRuleFixture(),
        forwardingRuleFixture(id: 'new', name: 'Grafana', localPort: 3000),
      ]);
      await storage.reconcile();

      expect([
        for (final tunnel in await storage.loadTunnels()) tunnel.name,
      ], containsAll(['Database', 'Grafana']));
    });

    test(
      'a rule it edits keeps the group and the rest of its tunnel',
      () async {
        final tunnel = (await storage.loadTunnels()).single;
        await storage.put(tunnel.copyWith(group: 'Databases'));
        await olderAppSets('nas', [forwardingRuleFixture(remotePort: 3306)]);
        await storage.reconcile();

        final edited = (await storage.loadTunnels()).single;
        expect(edited.remotePort, 3306);
        expect(edited.group, 'Databases');
        expect(edited.updatedAt, DateTime(2026, 6));
      },
    );

    test('a rule it deletes only stops starting with the machine', () async {
      await olderAppSets('nas', const []);
      await storage.reconcile();

      final tunnel = (await storage.loadTunnels()).single;
      expect(tunnel.startsWithMachine, isFalse);
      expect(await rulesOf('nas'), isEmpty);
    });

    test('a tunnel deleted here does not come back from its list', () async {
      await storage.delete((await storage.loadTunnels()).single.id);

      expect(await storage.reconcile(), isTrue);
      expect(await storage.loadTunnels(), isEmpty);
      expect(await rulesOf('nas'), isEmpty);
    });

    test('a tunnel that no longer starts with the machine leaves its list, '
        'and one that does joins it', () async {
      final tunnel = (await storage.loadTunnels()).single;
      await storage.put(tunnel.copyWith(startsWithMachine: false));
      await storage.reconcile();
      expect(await rulesOf('nas'), isEmpty);

      await storage.put(tunnel.copyWith(startsWithMachine: true));
      await storage.reconcile();
      expect((await rulesOf('nas')).single.id, tunnel.id);
    });
  });

  group('an old copy of the machine from a device that was behind', () {
    test('does not undo a change of the tunnel', () async {
      final old = [forwardingRuleFixture()];
      await profiles.addProfile(machine(rules: old));
      await storage.reconcile();
      final tunnel = (await storage.loadTunnels()).single;
      await storage.put(
        tunnel.withRule(
          forwardingRuleFixture(localPort: 15432),
          updatedAt: DateTime(2026, 5),
        ),
      );
      await storage.reconcile();

      await olderAppSets('nas', old);
      expect(await storage.reconcile(), isTrue);

      expect((await storage.loadTunnels()).single.localPort, 15432);
      expect((await rulesOf('nas')).single.localPort, 15432);
    });

    test('nor takes the start with the machine away', () async {
      await profiles.addProfile(machine());
      await storage.reconcile();
      await storage.put(
        tunnelFixture(profileId: 'nas', startsWithMachine: true),
      );
      await storage.reconcile();

      await olderAppSets('nas', const []);
      await storage.reconcile();

      expect((await storage.loadTunnels()).single.startsWithMachine, isTrue);
    });

    test('an older app may still take its own edit back', () async {
      await profiles.addProfile(machine(rules: [forwardingRuleFixture()]));
      await storage.reconcile();
      await olderAppSets('nas', [forwardingRuleFixture(localPort: 15432)]);
      await storage.reconcile();
      expect((await storage.loadTunnels()).single.localPort, 15432);

      await olderAppSets('nas', [forwardingRuleFixture()]);
      await storage.reconcile();
      expect((await storage.loadTunnels()).single.localPort, 5432);
    });
  });

  test('deleting a machine deletes its tunnels alone', () async {
    await profiles.addProfile(machine(rules: [forwardingRuleFixture()]));
    await profiles.addProfile(
      machine(
        id: 'vps',
        rules: [forwardingRuleFixture(id: 'other')],
      ),
    );
    await storage.reconcile();

    await profiles.deleteProfile('nas');

    expect((await storage.loadTunnels()).single.profileId, 'vps');
  });

  test('a group takes its tunnels along when renamed or deleted', () async {
    final groups = GroupStorage(profiles: profiles, tunnels: storage);
    await groups.loadGroups();
    await groups.addGroup('Web');
    await storage.put(tunnelFixture(group: 'Web'));

    await groups.renameGroup('Web', 'Pages');
    expect((await storage.loadTunnels()).single.group, 'Pages');

    await groups.deleteGroup('Pages');
    expect(
      (await storage.loadTunnels()).single.group,
      GroupStorage.defaultGroup,
    );
  });

  test('one that cannot be read does not take the others with it', () async {
    await storage.put(tunnelFixture());
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList('tunnels_v1', [
      'not json',
      jsonEncode({'id': 'half'}),
      ...preferences.getStringList('tunnels_v1')!,
    ]);

    expect((await storage.loadTunnels()).single.id, 'grafana');
  });

  test('they sync as records apps from before them cannot open', () async {
    final local = StorageSyncLocal(profiles: profiles, tunnels: storage);
    final tunnel = tunnelFixture();
    await storage.put(tunnel);

    final record = (await local.readAll()).singleWhere(
      (record) => record.kind == SyncKind.tunnel,
    );
    expect(kSyncKindsEveryAppKnows, isNot(contains(record.kind)));
    expect(local.stores(record.kind), isTrue);
    expect(record.updatedAt, tunnel.updatedAt);

    await local.delete(record.kind, record.id);
    expect(await storage.loadTunnels(), isEmpty);
    await local.upsert(record);
    expect(await stored(), [tunnel.encode()]);
  });
}
