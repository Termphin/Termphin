import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/services/app/project_urls.dart';
import 'package:termphin/services/pro/pro_service.dart';
import 'package:termphin/widgets/account/pro_card.dart';
import 'package:termphin/widgets/pro/pro_offer_card.dart';
import 'package:termphin/widgets/ui/settings_tile.dart';

import '../../support/test_app.dart';

void main() {
  final t = AppLocale.en.buildSync();

  const urlLauncherChannel = MethodChannel('plugins.flutter.io/url_launcher');
  late List<String> launched;

  setUp(() {
    launched = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(urlLauncherChannel, (call) async {
          if (call.method == 'launch') {
            launched.add((call.arguments as Map)['url'] as String);
            return true;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(urlLauncherChannel, null);
    ProService.instance.active.value = false;
    ProService.instance.origin.value = ProOrigin.store;
    ProService.instance.endsAt.value = null;
    ProService.renewsOverride = null;
    ProService.offersOverride = null;
  });

  testWidgets('Pro from a store leads to where the store manages it', (
    tester,
  ) async {
    ProService.instance.active.value = true;
    await pumpTestApp(tester, const Scaffold(body: ProCard()));

    expect(find.text(t.account.pro.manage), findsOneWidget);
    expect(find.byKey(const ValueKey('proBoughtOnWeb')), findsNothing);
  });

  testWidgets(
    'Pro bought on the web says so on a phone, with no link out',
    (tester) async {
      ProService.instance.active.value = true;
      ProService.instance.origin.value = ProOrigin.web;
      await pumpTestApp(tester, const Scaffold(body: ProCard()));

      final row = tester.widget<SettingsTile>(
        find.byKey(const ValueKey('proBoughtOnWeb')),
      );
      expect(row.onTap, isNull);
      expect(row.trailing, SettingsTileTrailing.none);
      expect(find.text(t.account.pro.boughtOnWeb), findsOneWidget);
      expect(find.text(t.account.pro.manage), findsNothing);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'on a desktop Pro bought on the web leads to the plan on the web',
    (tester) async {
      ProService.instance.active.value = true;
      ProService.instance.origin.value = ProOrigin.web;
      await pumpTestApp(tester, const Scaffold(body: ProCard()));

      final row = tester.widget<SettingsTile>(
        find.byKey(const ValueKey('proBoughtOnWeb')),
      );
      expect(row.onTap, isNotNull);
      expect(row.trailing, SettingsTileTrailing.external);
    },
    variant: const TargetPlatformVariant({TargetPlatform.linux}),
  );

  testWidgets(
    'Pro from a code says so on a phone, with no store to send to',
    (tester) async {
      ProService.instance.active.value = true;
      ProService.instance.origin.value = ProOrigin.granted;
      await pumpTestApp(tester, const Scaffold(body: ProCard()));

      final row = tester.widget<SettingsTile>(
        find.byKey(const ValueKey('proGranted')),
      );
      expect(row.onTap, isNull);
      expect(row.trailing, SettingsTileTrailing.none);
      expect(find.text(t.account.pro.granted), findsOneWidget);
      expect(find.text(t.account.pro.grantedSubtitle), findsOneWidget);
      expect(find.text(t.account.pro.manage), findsNothing);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('Pro from a code shows the day it ends', (tester) async {
    final ends = DateTime(2027, 1, 4);
    ProService.instance.active.value = true;
    ProService.instance.origin.value = ProOrigin.granted;
    ProService.instance.endsAt.value = ends;
    await pumpTestApp(tester, const Scaffold(body: ProCard()));

    expect(
      find.text(
        t.account.pro.grantedUntil(date: DateFormat.yMMMd().format(ends)),
      ),
      findsOneWidget,
    );
  });

  for (final origin in ProOrigin.values) {
    testWidgets(
      'on a desktop Pro from ${origin.name} leads to the plan on the web',
      (tester) async {
        ProService.instance.active.value = true;
        ProService.instance.origin.value = origin;
        await pumpTestApp(tester, const Scaffold(body: ProCard()));

        await tester.tap(find.byType(SettingsTile).first);
        await tester.pumpAndSettle();

        expect(launched, ['${ProjectUrls.accountPage}/#plan']);
      },
      variant: const TargetPlatformVariant({TargetPlatform.linux}),
    );
  }

  testWidgets('without Pro there is the offer and neither row', (tester) async {
    ProService.instance.origin.value = ProOrigin.web;
    await pumpTestApp(tester, const Scaffold(body: ProCard()));

    expect(find.byType(ProOfferCard), findsOneWidget);

    expect(find.byKey(const ValueKey('proBoughtOnWeb')), findsNothing);
    expect(find.text(t.account.pro.manage), findsNothing);
  });

  group('upgrade to Lifetime', () {
    ProOffer offer(String period) =>
        ProOffer(package: _FakePackage(), price: r'$1', period: period);

    testWidgets('a store subscriber is offered Lifetime once it is on '
        'sale', (tester) async {
      ProService.instance.active.value = true;
      ProService.renewsOverride = () async => true;
      ProService.offersOverride = () async => [
        offer('monthly'),
        offer('lifetime'),
      ];
      await pumpTestApp(tester, const Scaffold(body: ProCard()));
      await tester.pump();

      expect(find.byKey(const ValueKey('proUpgradeLifetime')), findsOneWidget);
    });

    testWidgets('nothing to upgrade to while Lifetime is not sold, nor for '
        'Pro that does not renew', (tester) async {
      ProService.instance.active.value = true;
      ProService.renewsOverride = () async => true;
      ProService.offersOverride = () async => [offer('monthly')];
      await pumpTestApp(tester, const Scaffold(body: ProCard()));
      await tester.pump();
      expect(find.byKey(const ValueKey('proUpgradeLifetime')), findsNothing);

      ProService.renewsOverride = () async => false;
      ProService.offersOverride = () async => [offer('lifetime')];
      await pumpTestApp(
        tester,
        const Scaffold(body: ProCard(key: ValueKey(2))),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('proUpgradeLifetime')), findsNothing);
    });
  });
}

class _FakePackage extends Fake implements Package {}
