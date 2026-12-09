import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/gate/gate_client.dart';

import '../../support/gate_fakes.dart';

void main() {
  test('the gate hangs off the live status server, path and all', () {
    expect(
      gateBaseUrl('', 'https://rt.termphin.dev/dev/').toString(),
      'https://rt.termphin.dev/dev/v1/gate',
    );
    expect(
      gateBaseUrl('', 'https://rt.termphin.dev').toString(),
      'https://rt.termphin.dev/v1/gate',
    );
    expect(
      gateBaseUrl('http://127.0.0.1:8090/v1/gate').toString(),
      'http://127.0.0.1:8090/v1/gate',
    );
  });

  test('a call reaches its path below the gate with its query', () async {
    final gate = FakeGate();
    await gate.client.call('GET', '/sync/records', query: {'since': 'e.4'});
    final url = gate.requests.single.url;
    expect(url.path, '/v1/gate/sync/records');
    expect(url.queryParameters, {'since': 'e.4'});
  });

  test('a refused token is fetched afresh and tried once more', () async {
    var answers = [401, 200];
    final gate = FakeGate(
      respond: (_) => (status: answers.removeAt(0), body: const {'ok': true}),
    );
    expect(await gate.client.call('GET', '/servers'), {'ok': true});
    expect(gate.tokens, [false, true]);
    answers = [401, 401];
    await expectLater(
      gate.client.call('GET', '/servers'),
      throwsA(
        isA<GateException>().having(
          (error) => error.failure,
          'failure',
          GateFailure.unauthorized,
        ),
      ),
    );
  });

  test('every refusal says what it is', () async {
    const expected = {
      402: GateFailure.notPro,
      404: GateFailure.notFound,
      409: GateFailure.exists,
      400: GateFailure.invalid,
      429: GateFailure.limited,
      413: GateFailure.overQuota,
      503: GateFailure.network,
      502: GateFailure.network,
    };
    for (final MapEntry(key: status, value: failure) in expected.entries) {
      final gate = FakeGate(respond: (_) => (status: status, body: null));
      await expectLater(
        gate.client.call('GET', '/servers'),
        throwsA(
          isA<GateException>().having((e) => e.failure, '$status', failure),
        ),
      );
    }
  });

  test('a version too old for the server is remembered for a notice', () async {
    final gate = FakeGate(respond: (_) => (status: 426, body: null));
    await expectLater(
      gate.client.call('GET', '/servers'),
      throwsA(isA<GateException>()),
    );
    expect(gate.client.updateRequired.value, isTrue);
  });

  test('a network failure is a network failure', () async {
    final client = GateClient(
      send:
          (
            String method,
            Uri url, {
            Object? body,
            required String token,
            required String version,
          }) => throw const SocketException('down'),
      token: ({bool force = false}) async => 'token',
      version: () async => '1.18.0',
      base: Uri.parse('https://gate.test/v1/gate'),
    );
    await expectLater(
      client.call('GET', '/servers'),
      throwsA(
        isA<GateException>().having(
          (e) => e.failure,
          'failure',
          GateFailure.network,
        ),
      ),
    );
  });

  test('nobody signed in sends nothing', () async {
    var sent = false;
    final client = GateClient(
      send:
          (
            String method,
            Uri url, {
            Object? body,
            required String token,
            required String version,
          }) async {
            sent = true;
            return (status: 200, body: null);
          },
      token: ({bool force = false}) async => null,
      version: () async => '1.18.0',
      base: Uri.parse('https://gate.test/v1/gate'),
    );
    await expectLater(
      client.call('GET', '/servers'),
      throwsA(
        isA<GateException>().having(
          (e) => e.failure,
          'failure',
          GateFailure.signedOut,
        ),
      ),
    );
    expect(sent, isFalse);
  });

  test('changed messages reach whoever listens, others are ignored', () async {
    final signals = GateSignals.forTesting();
    final seen = <GateChange>[];
    signals.changes.listen(seen.add);
    signals.receive({'type': 'changed', 'scope': 'sync', 'cursor': 'e.3'});
    signals.receive({'type': 'changed'});
    signals.local(GateScope.servers);
    await FakeGate.settle();
    expect(seen, [
      (scope: 'sync', cursor: 'e.3'),
      (scope: 'servers', cursor: null),
    ]);
  });
}
