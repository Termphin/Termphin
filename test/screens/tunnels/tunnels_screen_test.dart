import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/models/profile_group.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/models/tunnel.dart';
import 'package:termphin/providers/groups_provider.dart';
import 'package:termphin/providers/profiles_provider.dart';
import 'package:termphin/providers/tunnels_provider.dart';
import 'package:termphin/screens/tunnels/tunnel_form_screen.dart';
import 'package:termphin/screens/tunnels/tunnels_screen.dart';
import 'package:termphin/widgets/ui/selection_action_bar.dart';

import '../../support/fakes.dart';
import '../../support/fixtures.dart';
import '../../support/test_app.dart';
import '../../support/tunnel_fakes.dart';

void main() {
  final t = AppLocale.en.buildSync();
  late FakeTunnelManager manager;
  late ProviderContainer container;

  Future<void> pump(
    WidgetTester tester, {
    List<Tunnel> tunnels = const [],
    List<SshProfile>? machines,
  }) async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    manager = FakeTunnelManager();
    final profiles = FakeProfileStorage(
      machines ?? [profileFixture(name: 'NAS')],
    );
    final storage = FakeTunnelStorage();
    container = ProviderContainer.test(
      overrides: [
        profileStorageProvider.overrideWithValue(profiles),
        groupStorageProvider.overrideWithValue(
          FakeGroupStorage(
            initialGroups: const [
              ProfileGroup(name: 'General'),
              ProfileGroup(name: 'Web'),
            ],
          ),
        ),
        tunnelStorageProvider.overrideWithValue(storage),
        tunnelManagerProvider.overrideWithValue(manager),
      ],
    );
    await storage.putAll(tunnels);
    await container.read(tunnelsProvider.notifier).loaded;
    await container.read(profileGroupsProvider.notifier).loadGroups();
    await pumpTestApp(tester, const TunnelsScreen(), container: container);
    await tester.pumpAndSettle();
  }

  testWidgets('an empty list says what it is for and offers one', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text(t.tunnels.emptyTitle), findsOneWidget);

    await tester.tap(find.text(t.tunnels.newTitle));
    await tester.pumpAndSettle();
    expect(find.byType(TunnelFormScreen), findsOneWidget);
  });

  testWidgets('tunnels stand under their group', (tester) async {
    await pump(
      tester,
      tunnels: [
        tunnelFixture(group: 'Web'),
        tunnelFixture(id: 'db', name: 'Database', page: null),
        tunnelFixture(id: 'lost', name: 'Lost', group: 'Deleted elsewhere'),
      ],
    );
    double y(String text) => tester.getTopLeft(find.text(text).last).dy;

    expect(y('Database'), lessThan(y('Grafana')));
    expect(y('Lost'), lessThan(y('Grafana')));
    expect(find.text('Deleted elsewhere'), findsNothing);
  });

  testWidgets('a switch turns its tunnel on and off without leaving the list', (
    tester,
  ) async {
    await pump(tester, tunnels: [tunnelFixture()]);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text(t.tunnels.open), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text(t.tunnels.open), findsNothing);
    expect(manager.calls, ['+grafana', '-grafana']);
  });

  testWidgets('a tap edits the tunnel', (tester) async {
    await pump(tester, tunnels: [tunnelFixture()]);
    await tester.tap(find.text('Grafana'));
    await tester.pumpAndSettle();
    expect(find.text(t.tunnels.editTitle), findsOneWidget);
  });

  testWidgets('one of an open session stands apart until it is saved', (
    tester,
  ) async {
    await pump(
      tester,
      tunnels: [tunnelFixture(id: 'db', name: 'Database')],
    );
    container
        .read(sessionTunnelsProvider.notifier)
        .put(tunnelFixture(name: 'Just now'));
    await tester.pumpAndSettle();
    double y(String text) => tester.getTopLeft(find.text(text).last).dy;
    expect(y(t.tunnels.temporary), lessThan(y('Just now')));
    expect(y('Just now'), lessThan(y('Database')));

    await tester.tap(find.text(t.common.save));
    await tester.pumpAndSettle();
    expect(find.text(t.tunnels.temporary), findsNothing);
    expect(find.text(t.tunnels.kept(name: 'Just now')), findsOneWidget);
    expect(container.read(tunnelsProvider), hasLength(2));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('chosen ones are deleted together', (tester) async {
    await pump(
      tester,
      tunnels: [
        tunnelFixture(),
        tunnelFixture(id: 'db', name: 'Database'),
        tunnelFixture(id: 'keep', name: 'Kept'),
      ],
    );
    await tester.longPress(find.text('Grafana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Database'));
    await tester.pumpAndSettle();
    expect(find.byType(Switch), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(SelectionActionBar),
        matching: find.byIcon(PhosphorIconsRegular.trash),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.delete).last);
    await tester.pumpAndSettle();

    expect(container.read(tunnelsProvider).single.id, 'keep');
  });

  testWidgets('one deleted while it was on tells the manager', (tester) async {
    await pump(tester, tunnels: [tunnelFixture()]);
    expect(manager.known, hasLength(1));
    await container.read(tunnelsProvider.notifier).delete(['grafana']);
    expect(manager.known, isEmpty);
  });

  testWidgets('its machine deleted elsewhere is said, not hidden', (
    tester,
  ) async {
    await pump(tester, tunnels: [tunnelFixture(profileId: 'gone')]);
    expect(find.text(t.tunnels.machineGone), findsOneWidget);
  });
}
