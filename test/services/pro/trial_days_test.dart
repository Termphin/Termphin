import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:termphin/services/pro/pro_service.dart';

void main() {
  test('a trial in days or weeks is counted in days', () {
    expect(trialDaysOf(1, PeriodUnit.week), 7);
    expect(trialDaysOf(2, PeriodUnit.week), 14);
    expect(trialDaysOf(3, PeriodUnit.day), 3);
  });

  group('claimSaysPro', () {
    final now = DateTime.utc(2026, 11, 14, 14);
    final ms = now.millisecondsSinceEpoch;

    test('counts Pro until the expiry the token carries', () {
      expect(claimSaysPro({'pro': true, 'proUntil': ms + 1}, now), isTrue);
      expect(claimSaysPro({'pro': true, 'proUntil': ms}, now), isFalse);
    });

    test('counts a lifetime purchase, which has no expiry', () {
      expect(claimSaysPro({'pro': true}, now), isTrue);
    });

    test('counts nothing without the claim', () {
      expect(claimSaysPro({'pro': false}, now), isFalse);
      expect(claimSaysPro(null, now), isFalse);
    });
  });

  test('a month is no fixed number of days to promise', () {
    expect(trialDaysOf(1, PeriodUnit.month), isNull);
    expect(trialDaysOf(1, PeriodUnit.year), isNull);
  });

  group('discounts', () {
    PricingPhase phase(
      int micros, {
      int? cycles,
      String iso = 'P1M',
      int value = 1,
      PeriodUnit unit = PeriodUnit.month,
      OfferPaymentMode mode = OfferPaymentMode.discountedRecurringPayment,
    }) => PricingPhase(
      Period(unit, value, iso),
      RecurrenceMode.finiteRecurring,
      cycles,
      Price(r'$1.99', micros, 'USD'),
      mode,
    );

    test('Play\'s discounted phase becomes the discount', () {
      final intro = introOfPhase(phase(1990000, cycles: 3))!;
      expect(intro.price, r'$1.99');
      expect(intro.amount, closeTo(1.99, 0.0001));
      expect(intro.cycles, 3);
      expect(intro.total, 3);
      expect(intro.unit, PeriodUnit.month);
    });

    test('a payment up front for three months is one cycle of three', () {
      final intro = introOfPhase(
        phase(
          4990000,
          cycles: 1,
          iso: 'P3M',
          value: 3,
          mode: OfferPaymentMode.singlePayment,
        ),
      )!;
      expect((intro.cycles, intro.length, intro.total), (1, 3, 3));
    });

    test('a free phase is a trial, not a discount', () {
      expect(introOfPhase(phase(0, mode: OfferPaymentMode.freeTrial)), isNull);
      expect(introOfPhase(null), isNull);
    });

    test('the App Store\'s paid intro offer is a discount, its free one '
        'is not', () {
      const paid = IntroductoryPrice(
        1.99,
        r'$1.99',
        'P1M',
        3,
        PeriodUnit.month,
        1,
      );
      const free = IntroductoryPrice(0, r'$0.00', 'P1W', 1, PeriodUnit.week, 1);
      final intro = introOfApple(paid)!;
      expect((intro.price, intro.cycles, intro.total), (r'$1.99', 3, 3));
      expect(introOfApple(free), isNull);
      expect(introOfApple(null), isNull);
    });

    test('an App Store trial or discount shows only to an account known to '
        'get it', () {
      expect(
        appleGivesIntro(IntroEligibilityStatus.introEligibilityStatusEligible),
        isTrue,
      );
      for (final status in [
        IntroEligibilityStatus.introEligibilityStatusIneligible,
        IntroEligibilityStatus.introEligibilityStatusUnknown,
        IntroEligibilityStatus.introEligibilityStatusNoIntroOfferExists,
        null,
      ]) {
        expect(appleGivesIntro(status), isFalse, reason: '$status');
      }
    });
  });
}
