import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/gate/gate_client.dart';
import 'package:termphin/services/push/notify_prefs_store.dart';

import '../../support/gate_fakes.dart';

void main() {
  late FakeGate gate;

  GateNotifyPrefsStore store() =>
      GateNotifyPrefsStore(client: gate.client, signals: gate.signals);

  const unnamed = NotifyDestination(id: 'd1', platform: 'android');

  setUp(() {
    gate = FakeGate();
  });

  test('a device is listed with its kind, switch and name', () async {
    gate.respond = (_) => (
      status: 200,
      body: const {
        'devices': [
          {
            'id': 'd1',
            'platform': 'ios',
            'updatedAt': '2026-03-01T00:00:00Z',
            'kind': 'tablet',
            'enabled': false,
            'name': 'Kitchen',
            'hasPrefs': true,
          },
          {'id': 'd2', 'platform': 'android', 'enabled': true},
        ],
      },
    );
    final listed = await store().fetch();
    expect(listed.first.id, 'd1');
    expect(listed.first.kind, NotifyDeviceKind.tablet);
    expect(listed.first.enabled, isFalse);
    expect(listed.first.name, 'Kitchen');
    expect(listed.first.hasPrefs, isTrue);
    expect(listed.last.hasPrefs, isFalse);
    expect(listed.last.kind, isNull);
  });

  test('lists no more devices than the relay reaches', () {
    final all = [
      for (var i = 0; i < kRelayMaxDevices + 3; i++)
        NotifyDestination(
          id: 'd$i',
          platform: 'android',
          registeredAt: DateTime.utc(2026, 1, 1 + i),
        ),
    ];
    final listed = NotifyDestination.listed(all);
    expect(listed, hasLength(kRelayMaxDevices));
    expect(listed.first.id, 'd${kRelayMaxDevices + 2}');
  });

  test('switching a device off sends only its switch', () async {
    await store().setEnabled('u1', unnamed, false);
    expect(gate.calls, ['PATCH /devices/d1/prefs']);
    expect(gate.requests.single.body, {'enabled': false});
  });

  test('a device says what it is, leaving its switch alone', () async {
    await store().describe('u1', 'd1', NotifyDeviceKind.phone);
    expect(gate.requests.single.body, {'kind': 'phone'});
  });

  test('naming a device sends only its name, trimmed', () async {
    await store().setName('u1', unnamed, '  Kitchen  ');
    expect(gate.requests.single.body, {'name': 'Kitchen'});
  });

  test('a blank name takes the device\'s name away', () async {
    await store().setName('u1', unnamed, '   ');
    expect(gate.requests.single.body, {'name': ''});
  });

  test('a refused write is reported, not swallowed', () async {
    gate.respond = (_) => (status: 503, body: null);
    await expectLater(
      store().setEnabled('u1', unnamed, false),
      throwsA(isA<GateException>()),
    );
  });

  test('a change to a device reads the list again', () async {
    gate.respond = (request) => request.method == 'GET'
        ? (status: 200, body: const {'devices': <Object?>[]})
        : (status: 200, body: const {'ok': true});
    final prefs = store();
    final subscription = prefs.list('u1').listen((_) {});
    await FakeGate.settle();
    await prefs.setEnabled('u1', unnamed, false);
    await FakeGate.settle();
    gate.signals.receive({'type': 'changed', 'scope': 'devices'});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await subscription.cancel();
    expect(gate.calls.where((c) => c == 'GET /devices').length, greaterThan(1));
  });
}
