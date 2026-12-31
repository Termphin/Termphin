import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/models/tunnel.dart';
import 'package:termphin/providers/groups_provider.dart';
import 'package:termphin/providers/profiles_provider.dart';
import 'package:termphin/providers/tunnels_provider.dart';
import 'package:termphin/widgets/terminal/tunnels_panel.dart';
import 'package:termphin/widgets/ui/empty_state.dart';

import '../../support/fakes.dart';
import '../../support/fixtures.dart';
import '../../support/test_app.dart';
import '../../support/tunnel_fakes.dart';

void main() {
  final t = AppLocale.en.buildSync();
  final machine = profileFixture(id: 'nas', name: 'NAS');
  late FakeTunnelManager manager;
  late ProviderContainer container;

  Future<void> pump(
    WidgetTester tester, {
    List<Tunnel> tunnels = const [],
    SshProfile? session,
  }) async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    manager = FakeTunnelManager();
    final profiles = FakeProfileStorage([
      machine,
      profileFixture(id: 'vps', name: 'VPS'),
    ]);
    final storage = FakeTunnelStorage();
    container = ProviderContainer.test(
      overrides: [
        profileStorageProvider.overrideWithValue(profiles),
        groupStorageProvider.overrideWithValue(FakeGroupStorage()),
        tunnelStorageProvider.overrideWithValue(storage),
        tunnelManagerProvider.overrideWithValue(manager),
      ],
    );
    await storage.putAll(tunnels);
    await container.read(tunnelsProvider.notifier).loaded;
    await pumpTestApp(
      tester,
      Scaffold(body: TunnelsPanel(machine: session ?? machine)),
      container: container,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('says so when the machine has no tunnels', (tester) async {
    await pump(tester, tunnels: [tunnelFixture(profileId: 'vps')]);

    expect(find.byType(EmptyStateHint), findsOneWidget);
    expect(find.text(t.tunnels.machineEmpty), findsOneWidget);
    expect(find.text('Grafana'), findsNothing);
  });

  testWidgets('lists the machine\'s own ones, without its name on each', (
    tester,
  ) async {
    await pump(
      tester,
      tunnels: [
        tunnelFixture(profileId: 'nas'),
        tunnelFixture(id: 'other', name: 'Elsewhere', profileId: 'vps'),
      ],
    );

    expect(find.text('Grafana'), findsOneWidget);
    expect(find.text('Elsewhere'), findsNothing);
    expect(find.text('NAS'), findsNothing);
  });

  testWidgets('the switch is the same tunnel the tab shows', (tester) async {
    await pump(tester, tunnels: [tunnelFixture(profileId: 'nas')]);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(manager.calls, ['+grafana']);
    expect(
      container.read(tunnelReportProvider('grafana')).status,
      TunnelStatus.active,
    );
  });

  testWidgets('a tunnel added here is on at once and in the tab', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text(t.tunnels.add));
    await tester.pumpAndSettle();
    expect(find.text('NAS'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('tunnelServicePortField')),
      '9090',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.save));
    await tester.pumpAndSettle();

    final added = container.read(tunnelsProvider).single;
    expect(added.profileId, 'nas');
    expect(manager.calls, ['+${added.id}']);
  });

  testWidgets('one of a quick connection is not saved', (tester) async {
    final quick = profileFixture(id: '${kQuickProfilePrefix}1', name: 'pi');
    await pump(tester, session: quick);
    await tester.tap(find.text(t.tunnels.add));
    await tester.pumpAndSettle();

    expect(find.text(t.tunnels.startWithMachine), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('tunnelServicePortField')),
      '9090',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.save));
    await tester.pumpAndSettle();

    expect(container.read(quickTunnelsProvider), hasLength(1));
    expect(container.read(tunnelsProvider), isEmpty);
    expect(manager.calls, hasLength(1));
    expect(await container.read(tunnelStorageProvider).loadTunnels(), isEmpty);
  });
}
