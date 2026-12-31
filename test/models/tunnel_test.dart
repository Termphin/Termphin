import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/port_forwarding_rule.dart';
import 'package:termphin/models/tunnel.dart';
import 'package:termphin/services/storage/group_storage.dart';

import '../support/fixtures.dart';

void main() {
  test('survives being written and read', () {
    final tunnel = tunnelFixture(
      group: 'Web',
      page: TunnelPage.https,
      startsWithMachine: true,
    );
    expect(Tunnel.decode(tunnel.encode()).toJson(), tunnel.toJson());
  });

  test('reads a record that has only what it cannot do without', () {
    final json = tunnelFixture().toJson()
      ..remove('group')
      ..remove('page')
      ..remove('startsWithMachine')
      ..remove('updatedAt')
      ..remove('localHost');
    final tunnel = Tunnel.fromJson(json);
    expect(tunnel.group, GroupStorage.defaultGroup);
    expect(tunnel.page, isNull);
    expect(tunnel.startsWithMachine, isFalse);
    expect(tunnel.updatedAt, tunnel.createdAt);
    expect(tunnel.localHost, 'localhost');
  });

  test('a page kind from a newer app is no page here', () {
    final json = tunnelFixture().toJson()..['page'] = 'gopher';
    expect(Tunnel.fromJson(json).pageUrl, isNull);
  });

  test('only a port on this device has a page to open', () {
    expect(
      tunnelFixture(page: TunnelPage.https).pageUrl,
      Uri.parse('https://localhost:3000/'),
    );
    expect(tunnelFixture(page: null).pageUrl, isNull);
    expect(tunnelFixture(type: ForwardType.remote).pageUrl, isNull);
  });

  test('a database is not taken for a web page', () {
    for (final port in [22, 3306, 5432, 6379, 27017]) {
      expect(likelyPageOn(port), isNull, reason: '$port');
    }
    for (final port in [80, 3000, 8080, 9090]) {
      expect(likelyPageOn(port), TunnelPage.http, reason: '$port');
    }
    for (final port in [443, 8006, 8443]) {
      expect(likelyPageOn(port), TunnelPage.https, reason: '$port');
    }
  });

  test('one that moves out of a machine can be opened if it looks like a '
      'page', () {
    Tunnel moved(PortForwardingRule rule) =>
        Tunnel.fromRule(rule, profileId: 'nas', group: 'Home');
    expect(
      moved(forwardingRuleFixture(remotePort: 8006)).page,
      TunnelPage.https,
    );
    expect(moved(forwardingRuleFixture()).page, isNull);
    expect(
      moved(
        forwardingRuleFixture(type: ForwardType.remote, remotePort: 8080),
      ).page,
      isNull,
    );
  });

  test('says which port is opened and where it leads, by direction', () {
    final local = tunnelFixture(localPort: 13000, remotePort: 3000);
    expect(local.listenPort, 13000);
    expect(local.target, 'localhost:3000');

    final remote = tunnelFixture(
      type: ForwardType.remote,
      localPort: 5000,
      remotePort: 8080,
    );
    expect(remote.listenPort, 8080);
    expect(remote.target, 'localhost:5000');
  });
}
