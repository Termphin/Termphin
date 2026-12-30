import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/models/pro_source.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/providers/account_provider.dart';
import 'package:termphin/providers/relay_keys_provider.dart';
import 'package:termphin/screens/pro/pro_paywall_screen.dart';
import 'package:termphin/services/account/account_service.dart';
import 'package:termphin/services/pro/pro_service.dart';
import 'package:termphin/services/push/push_service.dart';
import 'package:termphin/services/realtime/live_presence.dart';
import 'package:termphin/services/settings/pro_settings.dart';
import 'package:termphin/widgets/profiles/machine_pro_button.dart';

import '../../support/test_app.dart';

class _Account extends AccountNotifier {
  @override
  AccountUser? build() =>
      const AccountUser(uid: 'u1', provider: AccountProvider.google);
}

SshProfile profile(String id) => SshProfile(
  id: id,
  name: id,
  host: '$id.example',
  port: 22,
  username: 'me',
  authMethod: AuthMethod.privateKey,
  createdAt: DateTime.utc(2026),
);

void main() {
  final t = AppLocale.en.buildSync();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(WidgetTester tester, {required bool pro}) async {
    final container = ProviderContainer(
      overrides: [
        accountProvider.overrideWith(_Account.new),
        relayKeysProvider.overrideWith(
          (ref) => Stream.value(const [
            RelayServer(keyId: 'k1', label: 'web', profileId: 'web'),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    await pumpTestApp(
      tester,
      Scaffold(
        body: Row(
          children: [
            MachineProButton(profile: profile('web'), pro: ValueNotifier(pro)),
            MachineProButton(profile: profile('db'), pro: ValueNotifier(pro)),
          ],
        ),
      ),
      container: container,
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'the bell is lit on a machine with something on, dim on one with nothing',
    (tester) async {
      await pump(tester, pro: true);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('machinePro-web')),
          matching: find.byIcon(PhosphorIconsFill.bellSimple),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('machinePro-db')),
          matching: find.byIcon(PhosphorIconsRegular.bellSimple),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('the bell breathes, with no menu, until the account answers, and '
      'gives up when it does not', (tester) async {
    final answer = StreamController<List<RelayServer>>();
    addTearDown(answer.close);
    final container = ProviderContainer(
      overrides: [
        accountProvider.overrideWith(_Account.new),
        relayKeysProvider.overrideWith((ref) => answer.stream),
      ],
    );
    addTearDown(container.dispose);
    Future<void> pumpBells(List<String> ids) => pumpTestApp(
      tester,
      Scaffold(
        body: Row(
          children: [
            for (final id in ids)
              MachineProButton(
                key: ValueKey(id),
                profile: profile(id),
                pro: ValueNotifier(true),
              ),
          ],
        ),
      ),
      container: container,
    );
    final checking = find.byKey(const ValueKey('machineProChecking-web'));
    final bell = find.byKey(const ValueKey('machinePro-web'));

    await pumpBells(['web']);
    await tester.pump();
    expect(checking, findsOneWidget);
    expect(bell, findsNothing);

    await tester.pump(LivePresence.patience);
    await tester.pump();
    expect(checking, findsNothing);
    expect(bell, findsOneWidget);

    await pumpBells(const []);
    await pumpBells(['web']);
    await tester.pump();
    expect(checking, findsOneWidget);
    answer.add(const [
      RelayServer(keyId: 'k1', label: 'web', profileId: 'web', live: true),
    ]);
    await tester.pump();
    await tester.pump();
    expect(checking, findsNothing);
    expect(
      find.descendant(
        of: bell,
        matching: find.byIcon(PhosphorIconsFill.bellSimple),
      ),
      findsOneWidget,
    );
  });

  group('without Pro', () {
    setUp(() {
      ProService.instance.settled.value = true;
      showProBellSetting.value = true;
    });
    tearDown(() {
      ProService.instance.settled.value = false;
      showProBellSetting.value = true;
    });

    final offer = find.byKey(const ValueKey('machineOffer-web'));

    for (final row in [t.serversPanel.notifications, t.serversPanel.live]) {
      testWidgets('"$row" in the dim bell opens the paywall', (tester) async {
        await pump(tester, pro: false);
        expect(find.byKey(const ValueKey('machinePro-web')), findsNothing);
        expect(find.text(t.account.pro.badge), findsNothing);

        await tester.tap(offer);
        await tester.pumpAndSettle();
        expect(find.text(t.account.pro.badge), findsNWidgets(2));
        expect(find.text(t.common.apply), findsNothing);

        await tester.tap(find.text(row));
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        final paywall = tester.widget<ProPaywallScreen>(
          find.byType(ProPaywallScreen),
        );
        expect(paywall.source, ProSource.machineBell);
      });
    }

    testWidgets('it can be taken off every machine for good', (tester) async {
      await pump(tester, pro: false);
      await tester.tap(offer);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.serversPanel.hideBell));
      await tester.pumpAndSettle();

      expect(offer, findsNothing);
      expect(find.byKey(const ValueKey('machineOffer-db')), findsNothing);
      expect(
        (await SharedPreferences.getInstance()).getBool('show_pro_bell'),
        isFalse,
      );
    });

    testWidgets('hidden, it still comes with Pro', (tester) async {
      showProBellSetting.value = false;
      await pump(tester, pro: true);
      expect(find.byKey(const ValueKey('machinePro-web')), findsOneWidget);
    });

    testWidgets('it waits until the account is known to have none', (
      tester,
    ) async {
      ProService.instance.settled.value = false;
      await pump(tester, pro: false);
      expect(offer, findsNothing);
    });
  });

  testWidgets('the bell menu ticks what is on, and ticking keeps it open', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        accountProvider.overrideWith(_Account.new),
        relayKeysProvider.overrideWith(
          (ref) => Stream.value(const [
            RelayServer(
              keyId: 'k1',
              label: 'web',
              profileId: 'web',
              notify: true,
              live: true,
            ),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    await pumpTestApp(
      tester,
      Scaffold(
        body: MachineProButton(
          profile: profile('web'),
          pro: ValueNotifier(true),
        ),
      ),
      container: container,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('machinePro-web')));
    await tester.pumpAndSettle();

    List<bool> ticks() => [
      for (final label in [t.serversPanel.notifications, t.serversPanel.live])
        tester.any(find.byKey(ValueKey('machineCheck-$label-true'))),
    ];
    expect(ticks(), [true, true]);

    await tester.tap(find.text(t.serversPanel.notifications));
    await tester.pumpAndSettle();
    expect(ticks(), [false, true]);
    expect(find.text(t.common.apply), findsOneWidget);
  });

  testWidgets('a machine without curl says why nothing arrives', (
    tester,
  ) async {
    final without = PushService.instance.machinesWithoutCurl;
    addTearDown(() => without.value = {});
    await pump(tester, pro: true);
    without.value = {'web', 'db'};
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('machinePro-web')));
    await tester.pumpAndSettle();
    expect(find.text(t.serversPanel.noCurlHint), findsOneWidget);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('machinePro-db')));
    await tester.pumpAndSettle();
    expect(find.text(t.serversPanel.noCurlHint), findsNothing);
  });
}
