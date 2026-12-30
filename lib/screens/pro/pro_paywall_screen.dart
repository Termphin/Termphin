import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:purchases_flutter/purchases_flutter.dart' show PeriodUnit;

import '../../i18n/strings.g.dart';
import '../../models/pro_source.dart';
import '../../providers/account_provider.dart';
import '../../services/analytics/analytics_service.dart';
import '../../services/app/legal_urls.dart';
import '../../services/app/project_urls.dart';
import '../../services/pro/pro_service.dart';
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import '../../widgets/account/pro_feature_sheet.dart';
import '../../widgets/pro/ascii_glow.dart';
import '../../widgets/pro/pro_benefits.dart';
import '../../widgets/pro/pro_welcome_dialog.dart';
import '../../widgets/ui/app_notifications.dart';
import '../../widgets/ui/app_sheet.dart';
import '../../widgets/ui/clipboard_and_links.dart';
import '../../widgets/ui/large_title_scaffold.dart';
import '../../widgets/ui/section_navigator.dart';
import '../settings/account_screen.dart';

/// Buying Pro: what it brings, the plans side by side, and one button.
///
/// One headline over a glow drawn in ASCII at the top, the features listed
/// one under another, and the chosen plan and the button in the app's
/// accent like every other choice and action in it.
/// The yearly plan is chosen to begin with and carries what it saves
/// against twelve months.
///
/// A signed-out visitor sees the same screen with the button turned into
/// "Sign in to continue", since a purchase belongs to an account. Opening it
/// with Pro already on, or finishing a purchase, closes it.
class ProPaywallScreen extends ConsumerStatefulWidget {
  const ProPaywallScreen({
    super.key,
    this.source,
    this.upgrade = false,
    @visibleForTesting this.offers,
  });

  /// Sells a subscriber Lifetime: only the one-time purchase, open while Pro
  /// is already on, and saying that it leaves the store subscription to be
  /// cancelled there - buying it does not stop the renewals.
  final bool upgrade;

  /// Where the paywall was opened from, carried onto every funnel event it
  /// sends so a purchase can be put down to the place that sold it.
  final ProSource? source;

  /// Stands in for the store's offers in tests, as if they had loaded.
  final List<ProOffer>? offers;

  /// Opens the paywall over whatever is showing, noting [source] - where
  /// the user was - for the funnel.
  static Future<void> show(
    BuildContext context, {
    required ProSource source,
    bool upgrade = false,
  }) {
    unawaited(
      AnalyticsService.instance.capture(
        AnalyticsEvent.paywallViewed,
        properties: {AnalyticsProperty.source: source.id},
      ),
    );
    return pushAppForm<void>(
      context,
      builder: (_) => ProPaywallScreen(source: source, upgrade: upgrade),
    );
  }

  @override
  ConsumerState<ProPaywallScreen> createState() => _ProPaywallScreenState();
}

class _ProPaywallScreenState extends ConsumerState<ProPaywallScreen> {
  final _glow = GlobalKey<AsciiGlowState>();

  /// The headline sits at the foot of the glow, clear of the close button
  /// and straight above the features; the glow dims around its middle.
  static const _headlineAt = Alignment(0, 0.55);
  List<ProOffer> _offers = const [];

  /// The longest free trial any plan here offers, for the line under the
  /// title; null when none does.
  int? get _trialDays => _offers
      .map((offer) => offer.trialDays)
      .whereType<int>()
      .fold<int?>(null, (longest, days) => max(longest ?? 0, days));

  /// The discount that takes most off, with its percent, for the line under
  /// the title when no plan has a trial; null when none is worth saying.
  (int, ProIntro)? get _bestIntro {
    (int, ProIntro)? best;
    for (final offer in _offers) {
      final percent = introPercent(offer);
      final intro = offer.intro;
      if (percent == null || intro == null) continue;
      if (best == null || percent > best.$1) best = (percent, intro);
    }
    return best;
  }

  ProOffer? _chosen;
  bool _loaded = false;
  bool _busy = false;
  bool _leaving = false;

  ProService get _pro => ProService.instance;

  bool get _canSell => widget.offers != null || _pro.available;

  @override
  void initState() {
    super.initState();
    ProWelcome.hold();
    unawaited(_load());
    if (!widget.upgrade) {
      _pro.active.addListener(_leaveIfPro);
      unawaited(_checkPro());
    }
  }

  @override
  void dispose() {
    _pro.active.removeListener(_leaveIfPro);
    ProWelcome.release();
    super.dispose();
  }

  /// Someone who already has Pro is never sold it again: the paywall checks
  /// with the store as it opens, and closes once Pro is known to be on the
  /// account - at opening, or when signing in brings it.
  Future<void> _checkPro() async {
    await _pro.refresh();
    if (mounted) _leaveIfPro();
  }

  /// Closes the paywall, saying so, once Pro is on. A purchase or restore
  /// in flight closes itself instead, when it has a thanks to give.
  void _leaveIfPro() {
    if (_leaving || _busy || !mounted || !_pro.active.value) return;
    _leaving = true;
    AppNotifications.info(
      context,
      Translations.of(context).account.pro.already,
    );
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    if (route == null || route.isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(route);
    }
  }

  /// What every funnel event from this paywall carries: where it was
  /// opened from, plus [extra].
  void _capture(
    AnalyticsEvent event, [
    Map<AnalyticsProperty, Object> extra = const {},
  ]) {
    final source = widget.source;
    unawaited(
      AnalyticsService.instance.capture(
        event,
        properties: {AnalyticsProperty.source: ?source?.id, ...extra},
      ),
    );
  }

  Future<void> _load() async {
    if (_loaded) setState(() => _loaded = false);
    List<ProOffer> offers = const [];
    var failed = false;
    try {
      offers = sortedOffers(widget.offers ?? await _pro.offers());
      if (widget.upgrade) {
        offers = [
          for (final offer in offers)
            if (offer.period == 'lifetime') offer,
        ];
      }
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    if (offers.isEmpty) {
      _capture(AnalyticsEvent.paywallOffersFailed, {
        AnalyticsProperty.reason: ref.read(accountProvider) == null
            ? 'not_signed_in'
            : failed
            ? 'error'
            : 'none',
      });
    }
    setState(() {
      _offers = offers;
      _chosen = offers.isEmpty ? null : offers.first;
      _loaded = true;
    });
  }

  /// Runs a purchase or restore. [failed] hears why one did not go through,
  /// as the store's own reason or `failed` for anything else.
  Future<void> _attempt(
    Future<void> Function() action, {
    required void Function(String reason) failed,
  }) async {
    final t = Translations.of(context);
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      if (_pro.active.value) {
        AppNotifications.success(context, t.account.pro.thanks);
        Navigator.of(context).pop();
        return;
      }
    } on ProException catch (error) {
      failed(analyticsName(error.failure));
      if (mounted && error.failure != ProFailure.cancelled) {
        AppNotifications.error(context, t.account.pro.failed);
      }
    } catch (_) {
      failed('failed');
      if (mounted) AppNotifications.error(context, t.account.pro.failed);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _buy(ProOffer offer) async {
    final plan = {AnalyticsProperty.plan: offer.period};
    _capture(AnalyticsEvent.purchaseStarted, plan);
    await _attempt(
      () async {
        await _pro.buy(offer);
        if (_pro.active.value) {
          _capture(AnalyticsEvent.purchaseCompleted, plan);
        }
      },
      failed: (reason) => _capture(AnalyticsEvent.purchaseFailed, {
        ...plan,
        AnalyticsProperty.reason: reason,
      }),
    );
  }

  /// Restores what the store has for this account. Finding none says so,
  /// since the screen would otherwise look as if nothing happened.
  Future<void> _restore() => _attempt(
    () async {
      await _pro.restore();
      _capture(AnalyticsEvent.restoreFinished, {
        AnalyticsProperty.outcome: _pro.active.value ? 'found' : 'none',
      });
      if (mounted && !_pro.active.value) {
        AppNotifications.info(
          context,
          Translations.of(context).account.pro.paywall.nothingToRestore,
        );
      }
    },
    failed: (reason) => _capture(AnalyticsEvent.restoreFinished, {
      AnalyticsProperty.outcome: 'failed',
      AnalyticsProperty.reason: reason,
    }),
  );

  Future<void> _signIn() async {
    await pushAppPage<void>(
      context,
      window: true,
      title: Translations.of(context).account.title,
      builder: (_) => const AccountScreen(),
    );
    if (!mounted) return;
    if (ref.read(accountProvider) != null) unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final p = t.account.pro.paywall;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final signedIn = ref.watch(accountProvider) != null;
    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: colors.backgroundPrimary.invisible,
        shape: const Border(),
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: p.close,
            icon: const Icon(PhosphorIconsRegular.x),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ContentGutter(
                maxWidth: _columnWidth,
                onlyWide: false,
                builder: (context, gutter) {
                  final sides = const EdgeInsets.symmetric(
                    horizontal: AppTheme.space24,
                  ).add(gutter);
                  return ListView(
                    padding: const EdgeInsets.only(bottom: AppTheme.space24),
                    children: [
                      Listener(
                        onPointerDown: (event) =>
                            _glow.currentState?.touch(event.localPosition),
                        onPointerMove: (event) =>
                            _glow.currentState?.touch(event.localPosition),
                        child: SizedBox(
                          height: AsciiGlow.headerHeight,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: AsciiGlow(
                                    key: _glow,
                                    quietAround: _headlineAt,
                                  ),
                                ),
                              ),
                              Align(
                                alignment: Alignment.bottomCenter,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppTheme.space24,
                                  ),
                                  child: Text(
                                    widget.upgrade
                                        ? p.upgradeHeadline
                                        : switch ((_trialDays, _bestIntro)) {
                                            (final days?, _) => p.trialHero(
                                              days: days,
                                            ),
                                            (
                                              null,
                                              (final percent, final intro)?,
                                            ) =>
                                              p.introHero(
                                                percent: percent,
                                                duration: introDuration(
                                                  intro.total,
                                                  intro.unit,
                                                  p,
                                                ),
                                              ),
                                            _ => p.tagline,
                                          },
                                    key: const ValueKey('paywallHeadline'),
                                    textAlign: TextAlign.center,
                                    style: text.displayLarge?.copyWith(
                                      fontFamily: AppTheme.displayFamily,
                                      fontSize: AppTheme.font40,
                                      height: 1.1,
                                      letterSpacing: -0.5,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.space24),
                      Padding(
                        padding: sides,
                        child: Column(
                          children: [
                            for (final benefit in ProBenefit.values)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppTheme.space10,
                                ),
                                child: ProBenefitRow(
                                  benefit: benefit,
                                  iconColor: colors.textSecondary,
                                  footer: switch (benefit.demo) {
                                    final demo? => _HowItWorks(demo: demo),
                                    null => null,
                                  },
                                ),
                              ),
                            _Feature(
                              icon: PhosphorIconsRegular.heart,
                              title: p.supportTitle,
                              body: p.supportBody,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            _Footer(
              plans: _plans(context, t, signedIn: signedIn),
              busy: _busy,
              signedIn: signedIn,
              chosen: _chosen,
              upgrade: widget.upgrade,
              canBuy: _chosen != null && _canSell,
              onBuy: () {
                final chosen = _chosen;
                if (chosen != null) _buy(chosen);
              },
              onSignIn: _signIn,
              onRestore: _restore,
            ),
          ],
        ),
      ),
    );
  }

  /// The plans to pick from. Signed out there are none to show - the store
  /// is asked only for an account - and that is said as what it is rather
  /// than as prices failing to load. A computer sells nothing itself: it
  /// points to the web account page and to the stores, where Pro is bought for
  /// the account.
  List<Widget> _plans(
    BuildContext context,
    Translations t, {
    required bool signedIn,
  }) {
    final p = t.account.pro.paywall;
    final text = Theme.of(context).textTheme;
    if (!_canSell && platformHas(PlatformFeature.webAccountLinks)) {
      Widget store(String key, String label, String url) => OutlinedButton(
        key: ValueKey(key),
        onPressed: () => unawaited(openExternalUrl(context, Uri.parse(url))),
        child: Text(label),
      );
      return [
        Text(
          t.account.pro.getOnPhoneBody,
          style: text.bodyMedium?.copyWith(color: context.colors.textSecondary),
        ),
        const SizedBox(height: AppTheme.space16),
        FilledButton(
          key: const ValueKey('paywallWeb'),
          onPressed: () => unawaited(
            openExternalUrl(context, Uri.parse(ProjectUrls.accountPage)),
          ),
          child: Text(t.account.pro.onTheWeb),
        ),
        const SizedBox(height: AppTheme.space12),
        Wrap(
          spacing: AppTheme.space8,
          runSpacing: AppTheme.space8,
          children: [
            store(
              'paywallGooglePlay',
              t.account.pro.googlePlay,
              ProjectUrls.googlePlay,
            ),
            store(
              'paywallAppStore',
              t.account.pro.appStore,
              ProjectUrls.appStore,
            ),
          ],
        ),
      ];
    }
    if (!_canSell) {
      return [Text(t.account.pro.unavailable, style: text.bodyMedium)];
    }
    if (!_loaded) {
      return const [
        Padding(
          padding: EdgeInsets.all(AppTheme.space16),
          child: Center(
            child: CircularProgressIndicator(strokeWidth: AppTheme.strokeWide),
          ),
        ),
      ];
    }
    if (_offers.isEmpty && !signedIn) {
      return [
        Text(p.signInForPrices, style: text.bodyMedium),
        const SizedBox(height: AppTheme.space10),
      ];
    }
    if (_offers.isEmpty) {
      return [
        Text(p.noOffers, style: text.bodyMedium),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _busy ? null : _load,
            child: Text(p.retry),
          ),
        ),
      ];
    }
    final monthly = _offers.where((o) => o.period == 'monthly').firstOrNull;
    return [
      _PlanCards(
        offers: _offers,
        chosen: _chosen,
        saving: (offer) =>
            introPercent(offer) ??
            (offer.period == 'annual' ? savingPercent(offer, monthly) : null),
        onPick: _busy ? null : (offer) => setState(() => _chosen = offer),
      ),
      const SizedBox(height: AppTheme.space16),
    ];
  }
}

/// Yearly first, then monthly, then anything else.
@visibleForTesting
List<ProOffer> sortedOffers(List<ProOffer> offers) {
  int rank(String period) => switch (period) {
    'annual' => 0,
    'monthly' => 1,
    _ => 2,
  };
  return [...offers]..sort((a, b) => rank(a.period).compareTo(rank(b.period)));
}

/// How much [yearly] saves against paying [monthly] twelve times, in whole
/// percent, or null when there is nothing worth saying.
@visibleForTesting
int? savingPercent(ProOffer yearly, ProOffer? monthly) {
  final year = yearly.amount;
  final month = monthly?.amount;
  if (year == null || month == null || month <= 0) return null;
  final percent = ((1 - year / (month * 12)) * 100).floor();
  return percent >= 5 ? percent : null;
}

/// How many months a period of [unit] holds, for comparing a discount with
/// the plan it is on; null for days and weeks, which no plan is billed in.
int? _months(PeriodUnit unit) => switch (unit) {
  PeriodUnit.month => 1,
  PeriodUnit.year => 12,
  _ => null,
};

/// How much [offer]'s discount takes off what the same stretch costs at the
/// full price, in whole percent, or null when there is none worth saying or
/// the two cannot be compared.
@visibleForTesting
int? introPercent(ProOffer offer) {
  final intro = offer.intro;
  final full = offer.amount;
  final perUnit = _months(intro?.unit ?? PeriodUnit.day);
  final planMonths = switch (offer.period) {
    'monthly' => 1,
    'annual' => 12,
    _ => null,
  };
  if (intro == null || full == null || full <= 0) return null;
  if (perUnit == null || planMonths == null) return null;
  final months = intro.total * perUnit;
  final paid = intro.amount * intro.cycles;
  final percent = ((1 - paid / (full * months / planMonths)) * 100).floor();
  return percent >= 5 ? percent : null;
}

/// [n] periods of [unit] in words: "3 months".
@visibleForTesting
String introDuration(
  int n,
  PeriodUnit unit,
  Translations$account$pro$paywall$en p,
) => switch (unit) {
  PeriodUnit.day => p.introDays(n: n),
  PeriodUnit.week => p.introWeeks(n: n),
  PeriodUnit.year => p.introYears(n: n),
  _ => p.introMonths(n: n),
};

/// [price] for one period of [unit]: "$1.99 a month".
String _perUnit(
  String price,
  PeriodUnit unit,
  Translations$account$pro$paywall$en p,
) => switch (unit) {
  PeriodUnit.day => p.perDay(price: price),
  PeriodUnit.week => p.perWeek(price: price),
  PeriodUnit.year => p.perYear(price: price),
  _ => p.perMonth(price: price),
};

/// What [intro] costs and for how long, the way the store charges it:
/// "$1.99 a month for 3 months", "$9.99 for 3 months".
@visibleForTesting
String introText(ProIntro intro, Translations$account$pro$paywall$en p) {
  final duration = introDuration(intro.total, intro.unit, p);
  if (intro.cycles == 1) {
    return p.introFor(price: intro.price, duration: duration);
  }
  if (intro.length == 1) {
    return p.introFor(
      price: _perUnit(intro.price, intro.unit, p),
      duration: duration,
    );
  }
  return p.introEvery(
    price: intro.price,
    period: introDuration(intro.length, intro.unit, p),
    duration: duration,
  );
}

/// One thing Pro adds: its icon, its name and a line on it, and for a
/// feature with a demo a link to how it works, which opens the demo's sheet
/// over the paywall.
/// The widest the features, plans and buttons run, upright on a tablet as
/// well as on its side: wider, the two plan cards and the button under them
/// stretch into bars.
const double _columnWidth = 480;

/// The line under the benefits that is not a feature: what Pro pays for.
class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.space10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppTheme.icon20, color: colors.textSecondary),
          const SizedBox(width: AppTheme.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleSmall),
                const SizedBox(height: AppTheme.space2),
                Text(
                  body,
                  style: text.bodySmall?.copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "How it works" under a benefit: its demo in a sheet, with no way to the
/// paywall - this is the paywall.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.demo});

  final ProFeature demo;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return TextButton.icon(
      key: ValueKey('paywallHowItWorks-${demo.name}'),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: AppTheme.space6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        foregroundColor: context.colors.primary,
        textStyle: text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      icon: const Icon(PhosphorIconsRegular.playCircle, size: AppTheme.icon16),
      label: Text(Translations.of(context).proFeature.howItWorks),
      onPressed: () =>
          unawaited(showProFeatureSheet(context, demo, offerPro: false)),
    );
  }
}

/// The plans side by side as cards of equal height, monthly first so the
/// yearly one sits under the thumb: its name, its price large with the
/// period small beside it, and a line under that. The chosen card takes a
/// tint of the accent and an accent edge; the yearly one wears what it
/// saves as a tilted tag on its corner.
class _PlanCards extends StatelessWidget {
  const _PlanCards({
    required this.offers,
    required this.chosen,
    required this.saving,
    required this.onPick,
  });

  final List<ProOffer> offers;
  final ProOffer? chosen;
  final int? Function(ProOffer offer) saving;
  final ValueChanged<ProOffer>? onPick;

  /// Monthly, then yearly, then anything else.
  static List<ProOffer> _shown(List<ProOffer> offers) {
    int rank(String period) => switch (period) {
      'monthly' => 0,
      'annual' => 1,
      _ => 2,
    };
    return [...offers]
      ..sort((a, b) => rank(a.period).compareTo(rank(b.period)));
  }

  /// The subscriptions side by side, and a one-time purchase as a wide row
  /// under them: three cards in a row left each price too little room on a
  /// phone.
  @override
  Widget build(BuildContext context) {
    final shown = _shown(offers);
    final subscriptions = [
      for (final offer in shown)
        if (offer.period != 'lifetime') offer,
    ];
    final once = [
      for (final offer in shown)
        if (offer.period == 'lifetime') offer,
    ];
    _PlanCard card(ProOffer offer, {bool wide = false}) => _PlanCard(
      offer: offer,
      selected: identical(offer, chosen),
      saving: saving(offer),
      wide: wide,
      onTap: onPick == null ? null : () => onPick!(offer),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (subscriptions.isNotEmpty)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, offer) in subscriptions.indexed) ...[
                  if (i > 0) const SizedBox(width: AppTheme.space10),
                  Expanded(child: card(offer)),
                ],
              ],
            ),
          ),
        for (final offer in once) ...[
          if (subscriptions.isNotEmpty)
            const SizedBox(height: AppTheme.space10),
          card(offer, wide: true),
        ],
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.offer,
    required this.selected,
    required this.saving,
    required this.onTap,
    this.wide = false,
  });

  final ProOffer offer;
  final bool selected;
  final int? saving;
  final VoidCallback? onTap;

  /// A row across the whole width - name and detail on the left, the price
  /// on the right - rather than a card beside the others.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final p = Translations.of(context).account.pro.paywall;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(AppTheme.radiusMd);
    final (name, suffix) = switch (offer.period) {
      'annual' => (p.yearly, p.perYearShort),
      'lifetime' => (p.lifetime, null),
      _ => (p.monthly, p.perMonthShort),
    };
    final intro = offer.intro;
    final full = offer.period == 'annual'
        ? p.perYearCompact(price: offer.price)
        : p.perMonthCompact(price: offer.price);
    final detail = intro != null
        ? p.introThen(
            duration: introDuration(intro.total, intro.unit, p),
            price: full,
          )
        : switch (offer.period) {
            'annual' => switch (offer.perMonth) {
              final perMonth? => p.perMonthCompact(price: perMonth),
              null => null,
            },
            'monthly' => p.billedMonthly,
            'lifetime' => p.lifetimeDetail,
            _ => null,
          };
    final planUnit = offer.period == 'annual'
        ? PeriodUnit.year
        : PeriodUnit.month;
    final shownSuffix = intro == null
        ? suffix
        : intro.cycles > 1 && intro.length == 1 && intro.unit == planUnit
        ? suffix
        : null;
    final wasText = intro == null
        ? null
        : Semantics(
            label: p.normalPrice(price: full),
            excludeSemantics: true,
            child: Text(
              full,
              key: ValueKey('paywallWasPrice-${offer.period}'),
              style: text.bodySmall?.copyWith(
                color: colors.textTertiary,
                decoration: TextDecoration.lineThrough,
                decorationColor: colors.textTertiary,
              ),
            ),
          );
    final nameText = Text(
      name,
      style: text.bodyMedium?.copyWith(color: colors.textSecondary),
    );
    final priceText = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text.rich(
        key: ValueKey('paywallPrice-${offer.period}'),
        maxLines: 1,
        softWrap: false,
        TextSpan(
          children: [
            TextSpan(
              text: intro?.price ?? offer.price,
              style: text.titleLarge?.copyWith(
                fontSize: AppTheme.font26,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            if (shownSuffix != null)
              TextSpan(
                text: shownSuffix,
                style: text.bodySmall?.copyWith(color: colors.textSecondary),
              ),
          ],
        ),
      ),
    );
    final detailText = detail == null
        ? null
        : Padding(
            padding: EdgeInsets.only(top: wide ? AppTheme.space2 : 0),
            child: Text(
              detail,
              style: text.bodySmall?.copyWith(
                color: selected ? colors.primary : colors.textTertiary,
              ),
            ),
          );
    return Semantics(
      selected: selected,
      button: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: AnimatedContainer(
                  duration: AppTheme.interactiveDuration,
                  curve: AppTheme.interactiveCurve,
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.primary.withValues(alpha: 0.14)
                        : colors.surfaceCard,
                    borderRadius: radius,
                    border: Border.all(
                      color: selected
                          ? colors.primary.withValues(alpha: 0.7)
                          : colors.surfaceCard,
                      width: AppTheme.strokeWide,
                    ),
                  ),
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.space16),
              child: wide
                  ? Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [nameText, ?detailText],
                          ),
                        ),
                        const SizedBox(width: AppTheme.space12),
                        priceText,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        nameText,
                        const SizedBox(height: AppTheme.space6),
                        ?wasText,
                        priceText,
                        if (detailText != null) ...[
                          const SizedBox(height: AppTheme.space4),
                          detailText,
                        ],
                      ],
                    ),
            ),
          ),
          if (saving case final percent?)
            Positioned(
              top: -AppTheme.space10,
              right: AppTheme.space10,
              child: Transform.rotate(
                angle: 0.12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.space8,
                    vertical: AppTheme.space2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.success,
                    borderRadius: BorderRadius.circular(AppTheme.radiusXs),
                  ),
                  child: Text(
                    p.saveShort(percent: '$percent'),
                    style: text.labelSmall?.copyWith(
                      color: colors.backgroundPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The one line of small print under the button for [offer]: what a trial
/// turns into, what a subscription costs and that it renews until cancelled
/// - what the stores require beside a subscription's purchase button - or,
/// for a one-time purchase, that nothing renews.
@visibleForTesting
String termsLine(ProOffer offer, Translations$account$pro$paywall$en p) {
  if (offer.period == 'lifetime') return p.termsLifetime;
  final price = offer.period == 'annual'
      ? p.perYear(price: offer.price)
      : p.perMonth(price: offer.price);
  final intro = switch (offer.intro) {
    final intro? => introText(intro, p),
    null => null,
  };
  return switch ((offer.trialDays, intro)) {
    (final days?, final intro?) => p.termsTrialIntro(
      days: days,
      intro: intro,
      price: price,
    ),
    (final days?, null) => p.termsTrial(days: days, price: price),
    (null, final intro?) => p.termsIntro(intro: intro, price: price),
    (null, null) => p.termsRenewing(price: price),
  };
}

/// The plans, the button, the restore link and the small print, pinned
/// under the scrolling part so the choice and the purchase never scroll
/// away.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.plans,
    required this.busy,
    required this.signedIn,
    required this.chosen,
    required this.upgrade,
    required this.canBuy,
    required this.onBuy,
    required this.onSignIn,
    required this.onRestore,
  });

  /// The plans to pick from, kept right above the button so the choice and
  /// the purchase are read together and neither scrolls away.
  final List<Widget> plans;
  final bool busy;
  final bool signedIn;

  /// The plan picked, whose trial and price the button and the small print
  /// state.
  final ProOffer? chosen;
  final bool upgrade;
  final bool canBuy;
  final VoidCallback onBuy;
  final VoidCallback onSignIn;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final p = t.account.pro.paywall;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final link = text.bodySmall?.copyWith(color: colors.textSecondary);
    return ContentGutter(
      maxWidth: _columnWidth,
      onlyWide: false,
      builder: (context, gutter) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.space24,
          AppTheme.space8,
          AppTheme.space24,
          AppTheme.space8,
        ).add(gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...plans,
            if (upgrade) ...[
              const SizedBox(height: AppTheme.space10),
              Text(
                p.upgradeKeepsSubscription,
                key: const ValueKey('paywallUpgradeNote'),
                style: text.bodySmall?.copyWith(color: colors.warning),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: AppTheme.space4),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(AppTheme.space48),
              ),
              onPressed: busy
                  ? null
                  : signedIn
                  ? (canBuy ? onBuy : null)
                  : onSignIn,
              child: busy
                  ? SizedBox.square(
                      dimension: AppTheme.icon20,
                      child: CircularProgressIndicator(
                        strokeWidth: AppTheme.strokeWide,
                        color: colors.onPrimary,
                      ),
                    )
                  : Text(
                      !signedIn
                          ? p.signInFirst
                          : chosen?.trialDays != null
                          ? p.startTrial(days: chosen!.trialDays!)
                          : p.subscribe,
                    ),
            ),
            const SizedBox(height: AppTheme.space4),
            if (chosen case final offer?)
              Text(
                termsLine(offer, p),
                key: const ValueKey('paywallLegal'),
                style: text.bodySmall,
                textAlign: TextAlign.center,
              ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                if (signedIn)
                  TextButton(
                    onPressed: busy ? null : onRestore,
                    child: Text(t.account.pro.restore, style: link),
                  ),
                TextButton(
                  onPressed: () => openExternalUrl(
                    context,
                    Uri.parse(LegalUrls.termsOfService),
                  ),
                  child: Text(p.terms, style: link),
                ),
                TextButton(
                  onPressed: () => openExternalUrl(
                    context,
                    Uri.parse(LegalUrls.privacyPolicy),
                  ),
                  child: Text(p.privacy, style: link),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
