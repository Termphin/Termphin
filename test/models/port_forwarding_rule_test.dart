import 'package:flutter_test/flutter_test.dart';

import 'package:termphin/models/port_forwarding_rule.dart';

import '../support/fixtures.dart';

void main() {
  group('PortForwardingRule', () {
    test('round-trips through JSON', () {
      final rule = forwardingRuleFixture(type: ForwardType.remote);

      expect(
        PortForwardingRule.fromJson(rule.toJson()).toJson(),
        rule.toJson(),
      );
    });

    test('uses safe defaults for legacy and unknown fields', () {
      final json = forwardingRuleFixture().toJson()
        ..['type'] = 'unsupported'
        ..remove('localHost');

      final rule = PortForwardingRule.fromJson(json);

      expect(rule.type, ForwardType.local);
      expect(rule.localHost, 'localhost');
    });
  });
}
