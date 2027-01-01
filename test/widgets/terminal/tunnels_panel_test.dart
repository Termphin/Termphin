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

  testWidgets('a tunnel added here is on at once, and saved only when asked', (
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
    expect(find.text(t.tunnels.startWithMachine), findsNothing);
    await tester.tap(find.text(t.tunnels.turnOn));
    await tester.pumpAndSettle();

    final added = container.read(sessionTunnelsProvider).single;
    expect(added.profileId, 'nas');
    expect(manager.calls, ['+${added.id}']);
    expect(container.read(tunnelsProvider), isEmpty);
    expect(find.text(t.tunnels.untilClosed), findsOneWidget);

    await tester.tap(find.text(t.common.save));
    await tester.pumpAndSettle();
    expect(container.read(tunnelsProvider).single.id, added.id);
    expect(container.read(sessionTunnelsProvider), isEmpty);
    expect(find.text(t.tunnels.untilClosed), findsNothing);
    expect(manager.calls, ['+${added.id}']);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('the form can save it right away', (tester) async {
    await pump(tester);
    await tester.tap(find.text(t.tunnels.add));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('tunnelServicePortField')),
      '9090',
    );
    await tester.pumpAndSettle();
    final keep = find.byKey(const ValueKey('tunnelKeep'));
    await tester.ensureVisible(keep);
    await tester.pumpAndSettle();
    await tester.tap(keep);
    await tester.pumpAndSettle();
    final starts = find.byKey(const ValueKey('tunnelStartsWithMachine'));
    await tester.ensureVisible(starts);
    await tester.pumpAndSettle();
    await tester.tap(starts);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.save));
    await tester.pumpAndSettle();

    final saved = container.read(tunnelsProvider).single;
    expect(saved.startsWithMachine, isTrue);
    expect(manager.calls, ['+${saved.id}']);
    expect(container.read(sessionTunnelsProvider), isEmpty);
  });

  testWidgets('one saved earlier is edited as one', (tester) async {
    await pump(tester, tunnels: [tunnelFixture(profileId: 'nas')]);
    await tester.tap(find.text('Grafana'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tunnelKeep')), findsNothing);
    expect(find.text(t.tunnels.startWithMachine), findsOneWidget);
  });

  testWidgets('one of a quick connection cannot be saved', (tester) async {
    final quick = profileFixture(id: '${kQuickProfilePrefix}1', name: 'pi');
    await pump(tester, session: quick);
    await tester.tap(find.text(t.tunnels.add));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('tunnelKeep')), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('tunnelServicePortField')),
      '9090',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.tunnels.turnOn));
    await tester.pumpAndSettle();

    expect(container.read(sessionTunnelsProvider), hasLength(1));
    expect(find.text(t.tunnels.untilClosed), findsOneWidget);
    expect(find.text(t.common.save), findsNothing);
    expect(container.read(tunnelsProvider), isEmpty);
    expect(manager.calls, hasLength(1));
    expect(await container.read(tunnelStorageProvider).loadTunnels(), isEmpty);
  });
}
