import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/models/pro_source.dart';
import 'package:termphin/providers/account_provider.dart';
import 'package:termphin/screens/pro/pro_paywall_screen.dart';
import 'package:termphin/services/account/account_service.dart';
import 'package:termphin/services/analytics/analytics_service.dart';
import 'package:termphin/services/pro/pro_service.dart';
import 'package:termphin/widgets/pro/feature_demos.dart';
import 'package:termphin/widgets/pro/pro_benefits.dart';
import 'package:termphin/widgets/pro/water_film.dart';

import '../../support/analytics_recorder.dart';
import '../../support/test_app.dart';

class _FakePackage extends Fake implements Package {}

class _SignedIn extends AccountNotifier {
  @override
  AccountUser? build() =>
      const AccountUser(uid: 'user-1', provider: AccountProvider.google);
}

ProviderContainer _signedIn() {
  final container = ProviderContainer(
    overrides: [accountProvider.overrideWith(_SignedIn.new)],
  );
  addTearDown(container.dispose);
  return container;
}

ProOffer _offer(
  String period, {
  double? amount,
  int? trialDays,
  String price = '',
  ProIntro? intro,
}) => ProOffer(
  package: _FakePackage(),
  price: price,
  period: period,
  amount: amount,
  trialDays: trialDays,
  intro: intro,
);

const _threeMonthsAt199 = ProIntro(
  price: r'$1.99',
  amount: 1.99,
  cycles: 3,
  length: 1,
  unit: PeriodUnit.month,
);

void main() {
  group('sortedOffers', () {
    test('yearly first, then monthly, then anything else', () {
      final sorted = sortedOffers([
        _offer('lifetime'),
        _offer('monthly'),
        _offer('annual'),
      ]);

      expect(sorted.map((offer) => offer.period), [
        'annual',
        'monthly',
        'lifetime',
      ]);
    });

    test('an empty list stays empty', () {
      expect(sortedOffers(const []), isEmpty);
    });
  });

  group('savingPercent', () {
    test('what a year saves against twelve months, in whole percent', () {
      expect(
        savingPercent(
          _offer('annual', amount: 90),
          _offer('monthly', amount: 10),
        ),
        25,
      );
    });

    test('a saving under five percent is not worth saying', () {
      expect(
        savingPercent(
          _offer('annual', amount: 117),
          _offer('monthly', amount: 10),
        ),
        isNull,
      );
    });

    test('nothing is said without a monthly plan or usable prices', () {
      expect(savingPercent(_offer('annual', amount: 90), null), isNull);
      expect(
        savingPercent(_offer('annual'), _offer('monthly', amount: 10)),
        isNull,
      );
      expect(
        savingPercent(
          _offer('annual', amount: 90),
          _offer('monthly', amount: 0),
        ),
        isNull,
      );
    });
  });

  testWidgets('the paywall lists every Pro benefit', (tester) async {
    await pumpTestApp(
      tester,
      const ProPaywallScreen(source: ProSource.settings, offers: []),
    );
    await tester.pump();

    for (final benefit in ProBenefit.values) {
      final row = find.byKey(ValueKey('proBenefit-${benefit.name}'));
      await tester.scrollUntilVisible(
        row,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(row, findsOneWidget);
    }
  });

  testWidgets('a computer sells nothing and points to the web and the stores', (
    tester,
  ) async {
    await pumpTestApp(
      tester,
      const ProPaywallScreen(source: ProSource.settings),
    );
    await tester.pump();

    final t = AppLocale.en.buildSync().account.pro;
    for (final key in ['paywallWeb', 'paywallGooglePlay', 'paywallAppStore']) {
      final button = find.byKey(ValueKey(key));
      await tester.scrollUntilVisible(
        button,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(button, findsOneWidget);
    }
    expect(find.text(t.getOnPhoneBody), findsOneWidget);
  }, variant: const TargetPlatformVariant({TargetPlatform.linux}));

  testWidgets('signed out, the paywall asks for a sign-in instead of saying '
      'prices failed, and reports why and from where', (tester) async {
    SharedPreferences.setMockInitialValues({});
    AnalyticsService.instance.resetForTest();
    await tester.runAsync(() => AnalyticsService.instance.setConsent(true));
    analyticsRecorder.clear();

    await pumpTestApp(
      tester,
      const ProPaywallScreen(source: ProSource.syncCard, offers: []),
    );
    await tester.pump();

    final t = AppLocale.en.buildSync().account.pro.paywall;
    expect(find.text(t.signInForPrices), findsOneWidget);
    expect(find.text(t.noOffers), findsNothing);

    final failed = analyticsRecorder.events.where(
      (event) => event.name == AnalyticsEvent.paywallOffersFailed.eventName,
    );
    expect(failed.single.parameters, {
      AnalyticsProperty.source.propertyName: 'sync_card',
      AnalyticsProperty.reason.propertyName: 'not_signed_in',
    });
  });

  testWidgets('how it works opens the demo over the paywall, with no way '
      'to a second paywall', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpTestApp(
      tester,
      const ProPaywallScreen(source: ProSource.syncCard, offers: []),
    );
    await tester.pump();

    final link = find.byKey(const ValueKey('paywallHowItWorks-liveStatus'));
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final demo = tester.widget<FeatureDemo>(find.byType(FeatureDemo));
    expect(demo.kind, FeatureDemoKind.live);
    final t = AppLocale.en.buildSync();
    expect(find.text(t.proFeature.seePro), findsNothing);
    for (final feature in ['notifications', 'commands']) {
      expect(
        find.byKey(ValueKey('paywallHowItWorks-$feature')),
        findsOneWidget,
      );
    }
  });

  group('trial', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('a plan with a free trial is the one headline', (tester) async {
      await pumpTestApp(
        tester,
        ProPaywallScreen(
          source: ProSource.liveStatus,
          offers: [_offer('annual', trialDays: 7), _offer('monthly')],
        ),
        container: _signedIn(),
      );
      await tester.pump();
      expect(find.text('Try Pro free for\u00a07\u00a0days'), findsOneWidget);
      expect(
        find.text(AppLocale.en.buildSync().account.pro.paywall.tagline),
        findsNothing,
      );
    });

    testWidgets('without one the headline is the tagline', (tester) async {
      await pumpTestApp(
        tester,
        ProPaywallScreen(
          source: ProSource.liveStatus,
          offers: [_offer('annual'), _offer('monthly')],
        ),
        container: _signedIn(),
      );
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('paywallHeadline'))).data,
        AppLocale.en.buildSync().account.pro.paywall.tagline,
      );
      expect(find.textContaining('free for'), findsNothing);
    });
  });

  group('footer', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('keeps to restore and the legal links', (tester) async {
      await pumpTestApp(
        tester,
        ProPaywallScreen(
          source: ProSource.syncCard,
          offers: [_offer('annual')],
        ),
        container: _signedIn(),
      );
      await tester.pump();

      final t = AppLocale.en.buildSync().account.pro;
      expect(find.text(t.restore), findsOneWidget);
    });
  });

  group('lifetime', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    List<ProOffer> plans() => [
      _offer('monthly', price: r'$4.99', amount: 4.99),
      _offer('annual', price: r'$39.99', amount: 39.99),
      _offer('lifetime', price: r'$69.00', amount: 69),
    ];

    testWidgets('the small print of a one-time purchase says it never '
        'renews', (tester) async {
      await pumpTestApp(
        tester,
        ProPaywallScreen(source: ProSource.syncCard, offers: plans()),
        container: _signedIn(),
      );
      await tester.pump();
      final p = AppLocale.en.buildSync().account.pro.paywall;
      String terms() =>
          tester.widget<Text>(find.byKey(const ValueKey('paywallLegal'))).data!;
      expect(terms(), p.termsRenewing(price: p.perYear(price: r'$39.99')));

      await tester.tap(find.text(p.lifetime));
      await tester.pump();

      expect(terms(), p.termsLifetime);
      expect(find.text(p.lifetimeDetail), findsOneWidget);
    });

    testWidgets('three plans on a narrow phone keep every price on one '
        'line', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await pumpTestApp(
        tester,
        ProPaywallScreen(source: ProSource.syncCard, offers: plans()),
        container: _signedIn(),
      );
      await tester.pump();

      for (final period in ['monthly', 'annual', 'lifetime']) {
        final price = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byKey(ValueKey('paywallPrice-$period')),
            matching: find.byType(RichText),
          ),
        );
        final oneLine = price.getMinIntrinsicHeight(double.infinity);
        expect(price.size.height, lessThan(oneLine * 1.5), reason: period);
      }
    });
  });

  group('water', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    final p = AppLocale.en.buildSync().account.pro.paywall;
    final water = find.byType(WaterStill);

    Future<void> pump(WidgetTester tester, {bool signedIn = true}) async {
      await pumpTestApp(
        tester,
        ProPaywallScreen(
          source: ProSource.settings,
          offers: [
            _offer('monthly', price: r'$4.99', amount: 4.99),
            _offer('annual', price: r'$39.99', amount: 39.99),
          ],
        ),
        container: signedIn ? _signedIn() : null,
      );
      await tester.pump();
    }

    Finder waterAt(Offset spot) => find.byElementPredicate((element) {
      if (element.widget is! WaterStill) return false;
      final box = element.renderObject! as RenderBox;
      return (box.localToGlobal(Offset.zero) & box.size).contains(spot);
    });

    testWidgets('fills the chosen plan and moves to the one tapped', (
      tester,
    ) async {
      await pump(tester);
      final yearly = tester.getCenter(find.text(p.yearly));
      final monthly = tester.getCenter(find.text(p.monthly));
      expect(waterAt(yearly), findsOneWidget);
      expect(waterAt(monthly), findsNothing);

      await tester.tapAt(monthly);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(waterAt(yearly), findsNothing);
      expect(waterAt(monthly), findsOneWidget);
    });

    testWidgets('lies under the button that buys, and nowhere else', (
      tester,
    ) async {
      await pump(tester);

      expect(
        waterAt(tester.getCenter(find.byType(FilledButton))),
        findsOneWidget,
      );
      expect(water, findsNWidgets(2));
      expect(find.byType(WaterFilm), findsNothing);
    });

    testWidgets('a button with nothing to buy stays off it', (tester) async {
      await pumpTestApp(
        tester,
        const ProPaywallScreen(source: ProSource.settings, offers: []),
        container: _signedIn(),
      );
      await tester.pump();

      expect(water, findsNothing);
    });

    testWidgets('stands still', (tester) async {
      await pump(tester);

      await tester.pumpAndSettle();

      expect(tester.binding.transientCallbackCount, 0);
      expect(water, findsNWidgets(2));
    });
  });

  testWidgets('the headline stays level with the close button however far '
      'the page is scrolled', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpTestApp(
      tester,
      ProPaywallScreen(
        source: ProSource.settings,
        offers: [_offer('annual', price: r'$39.99', trialDays: 7)],
      ),
      container: _signedIn(),
      size: const Size(360, 560),
    );
    await tester.pump();
    final headline = find.byKey(const ValueKey('paywallHeadline'));
    final close = find.byType(IconButton);
    void level() => expect(
      tester.getCenter(headline).dy,
      moreOrLessEquals(tester.getCenter(close).dy, epsilon: 1),
    );

    level();
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pump();

    level();
    expect(
      tester.getRect(headline).right,
      lessThanOrEqualTo(tester.getRect(close).left),
    );
  });

  testWidgets('upgrading a subscriber sells Lifetime alone, stays open with '
      'Pro on, and says the subscription is still to cancel', (tester) async {
    SharedPreferences.setMockInitialValues({});
    ProService.instance.active.value = true;
    addTearDown(() => ProService.instance.active.value = false);

    await pumpTestApp(
      tester,
      ProPaywallScreen(
        source: ProSource.account,
        upgrade: true,
        offers: [
          _offer('monthly', price: r'$4.99'),
          _offer('annual', price: r'$39.99'),
          _offer('lifetime', price: r'$69.00'),
        ],
      ),
      container: _signedIn(),
    );
    await tester.pump();

    final p = AppLocale.en.buildSync().account.pro.paywall;
    expect(find.byType(ProPaywallScreen), findsOneWidget);
    expect(find.text(p.lifetime), findsOneWidget);
    expect(find.text(p.monthly), findsNothing);
    expect(find.text(p.yearly), findsNothing);
    expect(find.text(p.upgradeKeepsSubscription), findsOneWidget);
    expect(find.text(p.upgradeHeadline), findsOneWidget);
  });

  group('discount', () {
    final p = AppLocale.en.buildSync().account.pro.paywall;
    setUp(() => SharedPreferences.setMockInitialValues({}));

    ProOffer discounted() => _offer(
      'monthly',
      price: r'$4.99',
      amount: 4.99,
      intro: _threeMonthsAt199,
    );

    test('what the discount takes off the same months at full price', () {
      expect(introPercent(discounted()), 60);
      expect(
        introPercent(_offer('monthly', price: r'$4.99', amount: 4.99)),
        isNull,
      );
      const upFront = ProIntro(
        price: r'$19.99',
        amount: 19.99,
        cycles: 1,
        length: 1,
        unit: PeriodUnit.year,
      );
      expect(introPercent(_offer('annual', amount: 39.99, intro: upFront)), 50);
    });

    test('the discount reads the way the store charges it', () {
      expect(introText(_threeMonthsAt199, p), r'$1.99 a month for 3 months');
      const upFront = ProIntro(
        price: r'$4.99',
        amount: 4.99,
        cycles: 1,
        length: 3,
        unit: PeriodUnit.month,
      );
      expect(introText(upFront, p), r'$4.99 for 3 months');
    });

    test('the small print gives the discount, then the full price', () {
      expect(
        termsLine(discounted(), p),
        r'$1.99 a month for 3 months, then $4.99 a month. Renews until you '
        'cancel.',
      );
      final both = _offer(
        'monthly',
        price: r'$4.99',
        amount: 4.99,
        trialDays: 7,
        intro: _threeMonthsAt199,
      );
      expect(
        termsLine(both, p),
        r'Free for 7 days, then $1.99 a month for 3 months, then $4.99 a '
        'month. Renews until you cancel.',
      );
    });

    testWidgets('a discounted plan shows its price, the full one struck '
        'through, what it takes off and the headline', (tester) async {
      await pumpTestApp(
        tester,
        ProPaywallScreen(
          source: ProSource.syncCard,
          offers: [
            discounted(),
            _offer('annual', price: r'$39.99', amount: 39.99),
          ],
        ),
        container: _signedIn(),
      );
      await tester.pump();

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('paywallHeadline')))
            .data!
            .replaceAll('\u00a0', ' '),
        '60% off your first 3 months',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('paywallPrice-monthly')))
            .textSpan!
            .toPlainText(),
        r'$1.99/mo',
      );
      final was = tester.widget<Text>(
        find.byKey(const ValueKey('paywallWasPrice-monthly')),
      );
      expect(was.data, r'$4.99/mo');
      expect(was.style?.decoration, TextDecoration.lineThrough);
      expect(find.text(p.saveShort(percent: '60')), findsOneWidget);
      expect(find.text(r'for 3 months, then $4.99/mo'), findsOneWidget);
    });
  });
}
