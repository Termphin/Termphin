import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/models/port_forwarding_rule.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/models/tunnel.dart';
import 'package:termphin/providers/groups_provider.dart';
import 'package:termphin/providers/profiles_provider.dart';
import 'package:termphin/providers/tunnels_provider.dart';
import 'package:termphin/screens/tunnels/tunnel_form_screen.dart';
import 'package:termphin/widgets/ui/app_form_field.dart';
import 'package:termphin/widgets/ui/settings_tile.dart';

import '../../support/fakes.dart';
import '../../support/fixtures.dart';
import '../../support/test_app.dart';
import '../../support/tunnel_fakes.dart';

void main() {
  final t = AppLocale.en.buildSync();
  late ProviderContainer container;

  Future<void> pump(
    WidgetTester tester, {
    Tunnel? existing,
    List<SshProfile>? machines,
  }) async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    final profiles = FakeProfileStorage(
      machines ?? [profileFixture(name: 'NAS')],
    );
    final storage = FakeTunnelStorage();
    container = ProviderContainer.test(
      overrides: [
        profileStorageProvider.overrideWithValue(profiles),
        groupStorageProvider.overrideWithValue(FakeGroupStorage()),
        tunnelStorageProvider.overrideWithValue(storage),
        tunnelManagerProvider.overrideWithValue(FakeTunnelManager()),
      ],
    );
    if (existing != null) await storage.put(existing);
    await container.read(tunnelsProvider.notifier).loaded;
    await pumpTestApp(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showTunnelFormScreen(context, existing: existing),
          child: const Text('go'),
        ),
      ),
      container: container,
      size: const Size(590, 1400),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }

  Finder field(String key) => find.byKey(ValueKey(key));

  String textOf(WidgetTester tester, String key) =>
      tester.widget<AppFormField>(field(key)).controller.text;

  bool isOn(WidgetTester tester, String key) =>
      tester.widget<SettingsSwitchTile>(field(key)).value;

  Future<void> type(WidgetTester tester, String key, String text) async {
    await tester.enterText(field(key), text);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text(t.common.save));
    await tester.pumpAndSettle();
  }

  testWidgets('one number typed is a whole tunnel', (tester) async {
    await pump(tester);
    expect(find.text('NAS'), findsOneWidget);

    await type(tester, 'tunnelServicePortField', '3000');
    expect(textOf(tester, 'tunnelOpenPortField'), '3000');
    expect(isOn(tester, 'tunnelWebPage'), isTrue);
    await save(tester);

    final saved = container.read(tunnelsProvider).single;
    expect(saved.type, ForwardType.local);
    expect(saved.target, 'localhost:3000');
    expect(saved.localPort, 3000);
    expect(saved.page, TunnelPage.http);
    expect(saved.name, isNull);
    expect(saved.startsWithMachine, isFalse);
  });

  testWidgets('what goes with the port follows it until it is set by hand', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, 'tunnelServicePortField', '443');
    expect(textOf(tester, 'tunnelOpenPortField'), '8443');
    expect(isOn(tester, 'tunnelHttps'), isTrue);

    await type(tester, 'tunnelOpenPortField', '9999');
    await tester.tap(field('tunnelWebPage'));
    await tester.pumpAndSettle();
    await type(tester, 'tunnelServicePortField', '3000');

    expect(textOf(tester, 'tunnelOpenPortField'), '9999');
    expect(isOn(tester, 'tunnelWebPage'), isFalse);
  });

  testWidgets('a port that is none is refused where it is typed', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, 'tunnelServicePortField', '3000');
    await type(tester, 'tunnelOpenPortField', '70000');

    expect(find.text(t.tunnels.portInvalid), findsOneWidget);
    await save(tester);
    expect(container.read(tunnelsProvider), isEmpty);
    expect(find.byType(TunnelFormScreen), findsOneWidget);
  });

  testWidgets('the other direction has no page and turns the ports round', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text(t.tunnels.toServer));
    await tester.pumpAndSettle();
    expect(field('tunnelWebPage'), findsNothing);

    await type(tester, 'tunnelServicePortField', '5000');
    await type(tester, 'tunnelOpenPortField', '8080');
    await save(tester);

    final saved = container.read(tunnelsProvider).single;
    expect(saved.type, ForwardType.remote);
    expect(saved.localPort, 5000);
    expect(saved.remotePort, 8080);
    expect(saved.page, isNull);
  });

  testWidgets('editing keeps what the tunnel is', (tester) async {
    final existing = tunnelFixture(
      localPort: 13000,
      group: 'Web',
      page: TunnelPage.https,
    );
    await pump(tester, existing: existing);
    expect(textOf(tester, 'tunnelOpenPortField'), '13000');

    await type(tester, 'tunnelNameField', 'Dashboards');
    await tester.tap(field('tunnelStartsWithMachine'));
    await tester.pumpAndSettle();
    await save(tester);

    final saved = container.read(tunnelsProvider).single;
    expect(saved.id, existing.id);
    expect(saved.name, 'Dashboards');
    expect(saved.group, 'Web');
    expect(saved.page, TunnelPage.https);
    expect(saved.createdAt, existing.createdAt);
    expect(saved.startsWithMachine, isTrue);
  });

  testWidgets('with several machines one has to be chosen', (tester) async {
    await pump(
      tester,
      machines: [
        profileFixture(name: 'NAS'),
        profileFixture(id: 'vps', name: 'VPS'),
      ],
    );
    await type(tester, 'tunnelServicePortField', '3000');
    await save(tester);
    expect(container.read(tunnelsProvider), isEmpty);

    await tester.tap(field('tunnelMachine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('VPS').last);
    await tester.pumpAndSettle();
    await save(tester);
    expect(container.read(tunnelsProvider).single.profileId, 'vps');
  });

  testWidgets(
    'iOS says that it pauses the app, where there is no page to open in it',
    (tester) async {
      await pump(tester);
      await type(tester, 'tunnelServicePortField', '5432');
      expect(find.text(t.tunnels.suspendNote), findsOneWidget);

      await type(tester, 'tunnelServicePortField', '3000');
      expect(find.text(t.tunnels.suspendNote), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  test('a system port is moved up, any other stays', () {
    expect(suggestedLocalPort(80), 8080);
    expect(suggestedLocalPort(443), 8443);
    expect(suggestedLocalPort(5432), 5432);
  });

  testWidgets('an open tunnel can be deleted where it is', (tester) async {
    await pump(tester, existing: tunnelFixture());
    await tester.ensureVisible(find.text(t.common.delete));
    await tester.tap(find.text(t.common.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.delete).last);
    await tester.pumpAndSettle();

    expect(find.byType(TunnelFormScreen), findsNothing);
    expect(container.read(tunnelsProvider), isEmpty);
  });
}
