import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/gate/gate_client.dart';
import 'package:termphin/services/push/relay_key_store.dart';

import '../../support/gate_fakes.dart';

void main() {
  late FakeGate gate;

  GateRelayKeyStore store() =>
      GateRelayKeyStore(client: gate.client, signals: gate.signals);

  setUp(() {
    gate = FakeGate(
      respond: (request) => request.method == 'GET'
          ? (
              status: 200,
              body: const {
                'servers': [
                  {
                    'id': 'old',
                    'label': 'db',
                    'notify': true,
                    'live': false,
                    'createdAt': '2026-01-01T00:00:00Z',
                  },
                  {
                    'id': 'new',
                    'label': 'web',
                    'profileId': 'p1',
                    'createdAt': '2026-02-01T00:00:00Z',
                    'lastSentAt': '2026-02-02T00:00:00Z',
                  },
                ],
              },
            )
          : (status: 200, body: const {'ok': true}),
    );
  });

  test('lists the account\'s keys, newest first', () async {
    final servers = await store().current('u1');
    expect(servers.map((s) => s.keyId), ['new', 'old']);
    expect(servers.first.profileId, 'p1');
    expect(servers.first.lastSentAt, DateTime.utc(2026, 2, 2));
    expect(servers.first.notify, isNull);
    expect(servers.last.live, isFalse);
  });

  test('registering a key sends what the server needs and no owner', () async {
    await store().create(
      'k1',
      uid: 'u1',
      secretHash: 'a' * 64,
      label: 'web',
      profileId: 'p1',
      live: true,
    );
    expect(gate.calls, ['POST /servers']);
    expect(gate.requests.single.body, {
      'id': 'k1',
      'secretHash': 'a' * 64,
      'label': 'web',
      'profileId': 'p1',
      'notify': true,
      'live': true,
    });
  });

  test('flipping one switch sends that one alone', () async {
    await store().setSwitches('k1', notify: false);
    expect(gate.calls, ['PATCH /servers/k1']);
    expect(gate.requests.single.body, {'notify': false});
  });

  test('flipping nothing sends nothing', () async {
    await store().setSwitches('k1');
    expect(gate.requests, isEmpty);
  });

  test('taking away a key that is already gone is done', () async {
    gate.respond = (_) => (status: 404, body: null);
    await store().delete('k1');
    expect(gate.calls, ['DELETE /servers/k1']);
  });

  test('a refused list surfaces as an error, not as no keys', () async {
    gate.respond = (_) => (status: 503, body: null);
    await expectLater(store().list('u1').first, throwsA(isA<GateException>()));
  });

  test('the list is read again when a key changes here or elsewhere, never on '
      'a timer', () async {
    final keys = store();
    final lists = <int>[];
    final subscription = keys.list('u1').listen((s) => lists.add(s.length));
    await FakeGate.settle();
    await FakeGate.settle();
    expect(lists, [2]);
    await keys.delete('old');
    await FakeGate.settle();
    gate.signals.receive({'type': 'changed', 'scope': 'servers'});
    await FakeGate.settle();
    gate.signals.receive({'type': 'changed', 'scope': 'devices'});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await subscription.cancel();
    expect(gate.calls.where((c) => c == 'GET /servers').length, lists.length);
    expect(lists.length, inInclusiveRange(2, 3));
  });
}
