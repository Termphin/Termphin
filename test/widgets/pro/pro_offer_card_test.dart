import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/models/pro_source.dart';
import 'package:termphin/screens/pro/pro_paywall_screen.dart';
import 'package:termphin/services/pro/pro_service.dart';
import 'package:termphin/widgets/pro/pro_offer_card.dart';
import 'package:termphin/widgets/pro/water_film.dart';
import 'package:termphin/widgets/ui/phin_icon.dart';

import '../../support/test_app.dart';

void main() {
  final t = AppLocale.en.buildSync();
  final trial = t.account.pro.paywall.startTrialShort;

  ProOffer offer({int? trialDays}) => ProOffer(
    package: _FakePackage(),
    price: r'$1',
    period: 'annual',
    trialDays: trialDays,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ProService.instance.settled.value = true;
  });

  tearDown(() {
    ProService.offersOverride = null;
    ProService.instance.settled.value = false;
  });

  Future<void> open(WidgetTester tester) async {
    await pumpTestApp(
      tester,
      const Scaffold(body: ProOfferCard(source: ProSource.settings)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('says what Pro gives, on water that never moves', (tester) async {
    await open(tester);

    expect(find.text(t.account.pro.offerTitle), findsOneWidget);
    expect(find.text(t.account.pro.offerBody), findsOneWidget);
    expect(find.byType(PhinIcon), findsOneWidget);
    expect(find.byType(WaterStill), findsOneWidget);
    expect(find.byType(WaterFilm), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    ProService.offersOverride = () async => [offer(trialDays: 7)];
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpTestApp(
      tester,
      const Scaffold(body: ProOfferCard(source: ProSource.settings)),
      size: const Size(320, 640),
    );
    await tester.pumpAndSettle();

    expect(find.text(trial), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('promises the trial the store gives this account', (
    tester,
  ) async {
    ProService.offersOverride = () async => [
      offer(),
      offer(trialDays: 7),
      offer(trialDays: 3),
    ];
    await open(tester);

    expect(find.text(trial), findsOneWidget);
    expect(find.text(t.account.pro.see), findsNothing);
  });

  testWidgets('promises no trial when there is none or the store fails', (
    tester,
  ) async {
    ProService.offersOverride = () async => [offer()];
    await open(tester);
    expect(find.text(t.account.pro.see), findsOneWidget);

    ProService.offersOverride = () async => throw Exception('offline');
    ProService.instance.settled.value = false;
    ProService.instance.settled.value = true;
    await tester.pumpAndSettle();
    expect(find.text(t.account.pro.see), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('asks the store only once the account has settled', (
    tester,
  ) async {
    var asked = 0;
    ProService.offersOverride = () async {
      asked++;
      return [offer(trialDays: 7)];
    };
    ProService.instance.settled.value = false;
    await open(tester);
    expect(asked, 0);
    expect(find.text(t.account.pro.see), findsOneWidget);

    ProService.instance.settled.value = true;
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(find.text(trial), findsOneWidget);
  });

  testWidgets('drops an answer that comes after the account signed out', (
    tester,
  ) async {
    final answer = Completer<List<ProOffer>>();
    ProService.offersOverride = () => answer.future;
    await open(tester);

    ProService.instance.settled.value = false;
    answer.complete([offer(trialDays: 7)]);
    await tester.pumpAndSettle();

    expect(find.text(trial), findsNothing);
  });

  testWidgets('the button opens the paywall', (tester) async {
    ProService.offersOverride = () async => [];
    await open(tester);

    await tester.tap(find.byKey(const ValueKey('proOfferButton')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(ProPaywallScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

class _FakePackage extends Fake implements Package {}
