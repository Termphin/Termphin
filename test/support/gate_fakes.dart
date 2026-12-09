import 'dart:async';

import 'package:termphin/services/gate/gate_client.dart';

/// One request the fake gate received.
typedef GateRequest = ({String method, Uri url, Object? body});

/// Termphin's server as the tests need it: answers from [respond], every
/// request kept in [requests].
class FakeGate {
  FakeGate({GateAnswer Function(GateRequest request)? respond})
    : respond =
          respond ?? ((_) => (status: 200, body: const <String, Object?>{}));

  GateAnswer Function(GateRequest request) respond;
  final requests = <GateRequest>[];
  final tokens = <bool>[];
  final signals = GateSignals.forTesting();

  late final client = GateClient(
    send:
        (
          String method,
          Uri url, {
          Object? body,
          required String token,
          required String version,
        }) async {
          final request = (method: method, url: url, body: body);
          requests.add(request);
          return respond(request);
        },
    token: ({bool force = false}) async {
      tokens.add(force);
      return 'token';
    },
    version: () async => '1.18.0',
    base: Uri.parse('https://gate.test/v1/gate'),
  );

  /// The paths asked for, with their methods: `GET /servers`.
  List<String> get calls => [
    for (final request in requests)
      '${request.method} ${request.url.path.replaceFirst('/v1/gate', '')}',
  ];

  /// Lets queued work run.
  static Future<void> settle() => Future<void>.delayed(Duration.zero);
}
