import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/models/port_forwarding_rule.dart';
import 'package:termphin/models/tunnel.dart';
import 'package:termphin/providers/groups_provider.dart';
import 'package:termphin/providers/profiles_provider.dart';
import 'package:termphin/providers/tunnels_provider.dart';
import 'package:termphin/services/ssh/tunnel_manager.dart';
import 'package:termphin/widgets/tunnels/tunnel_card.dart';

import '../../support/fakes.dart';
import '../../support/fixtures.dart';
import '../../support/test_app.dart';
import '../../support/tunnel_fakes.dart';

void main() {
  final t = AppLocale.en.buildSync();
  final machine = profileFixture(name: 'NAS');
  late FakeTunnelManager manager;
  late int taps;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    manager = FakeTunnelManager();
    taps = 0;
  });

  Future<void> pump(
    WidgetTester tester,
    Tunnel tunnel, {
    TunnelReport? report,
    bool machineGone = false,
  }) async {
    if (report != null) manager.report(tunnel.id, report);
    final container = ProviderContainer.test(
      overrides: [
        profileStorageProvider.overrideWithValue(FakeProfileStorage()),
        groupStorageProvider.overrideWithValue(FakeGroupStorage()),
        tunnelStorageProvider.overrideWithValue(FakeTunnelStorage()),
        tunnelManagerProvider.overrideWithValue(manager),
      ],
    );
    await pumpTestApp(
      tester,
      Scaffold(
        body: TunnelCard(
          tunnel: tunnel,
          machine: machineGone ? null : machine,
          onTap: () => taps++,
        ),
      ),
      container: container,
    );
    await tester.pump();
  }

  Switch toggle(WidgetTester tester) =>
      tester.widget<Switch>(find.byType(Switch));

  testWidgets('one that is off shows its machine and route, nothing to open', (
    tester,
  ) async {
    await pump(tester, tunnelFixture(localPort: 13000));

    expect(find.text('Grafana'), findsOneWidget);
    expect(find.text('NAS'), findsOneWidget);
    expect(find.text(':13000 → localhost:3000'), findsOneWidget);
    expect(find.text(t.tunnels.open), findsNothing);
    expect(toggle(tester).value, isFalse);
  });

  testWidgets('one without a name goes by its route, said once', (
    tester,
  ) async {
    await pump(tester, tunnelFixture(name: null, localPort: 13000));
    expect(find.text(':13000 → localhost:3000'), findsOneWidget);
  });

  testWidgets('a port on the server says so', (tester) async {
    await pump(
      tester,
      tunnelFixture(
        type: ForwardType.remote,
        remotePort: 8080,
        localPort: 5000,
        page: null,
      ),
    );
    expect(find.text('server:8080 → localhost:5000'), findsOneWidget);
  });

  testWidgets('a page can be opened once it is on', (tester) async {
    await pump(
      tester,
      tunnelFixture(),
      report: const TunnelReport(TunnelStatus.active),
    );
    expect(find.text('localhost:3000'), findsOneWidget);
    expect(find.text(t.tunnels.open), findsOneWidget);
  });

  testWidgets('one that is no page has nothing to open', (tester) async {
    await pump(
      tester,
      tunnelFixture(page: null),
      report: const TunnelReport(TunnelStatus.active),
    );
    expect(toggle(tester).value, isTrue);
    expect(find.text(t.tunnels.open), findsNothing);
  });

  testWidgets('one that lost its connection stays on and says so', (
    tester,
  ) async {
    await pump(
      tester,
      tunnelFixture(),
      report: const TunnelReport(TunnelStatus.waiting),
    );
    expect(find.text(t.tunnels.reconnecting), findsOneWidget);
    expect(toggle(tester).value, isTrue);
  });

  testWidgets('a failure says why, and a tap tries again', (tester) async {
    await pump(
      tester,
      tunnelFixture(),
      report: const TunnelReport(TunnelStatus.error, problem: 'Port taken.'),
    );
    expect(find.text('Port taken.'), findsOneWidget);

    await tester.tap(find.text(t.tunnels.tryAgain));
    await tester.pump();
    expect(manager.calls, ['+grafana']);
    expect(taps, 0);
  });

  testWidgets('one that waits for a sign-in offers it', (tester) async {
    await pump(
      tester,
      tunnelFixture(),
      report: TunnelReport(
        TunnelStatus.error,
        problem: t.tunnels.needsSignIn,
        needsSignIn: true,
      ),
    );
    await tester.tap(find.text(t.tunnels.signIn));
    await tester.pump();
    expect(manager.calls, ['+grafana']);
  });

  testWidgets('one whose machine is gone cannot be turned on', (tester) async {
    await pump(tester, tunnelFixture(), machineGone: true);

    expect(toggle(tester).onChanged, isNull);
    await tester.tap(find.text(t.tunnels.chooseMachine));
    expect(taps, 1);
  });

  test('the address it leads to is hidden with the names', () {
    final tunnel = tunnelFixture(name: null, remoteHost: 'db.internal');
    final hidden = tunnelRoute(t, tunnel, anonymize: true);
    expect(hidden, isNot(contains('db.internal')));
    expect(hidden, endsWith(':3000'));
    expect(
      hideTunnelHost('Nothing at db.internal:3000', tunnel, anonymize: true),
      isNot(contains('db.internal')),
    );
    expect(
      tunnelRoute(t, tunnelFixture(name: null), anonymize: true),
      contains('localhost'),
    );
  });
}
