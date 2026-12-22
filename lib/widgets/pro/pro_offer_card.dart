import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/pro_source.dart';
import '../../screens/pro/pro_paywall_screen.dart';
import '../../services/pro/pro_service.dart';
import '../../theme/theme.dart';
import '../ui/app_card.dart';
import 'pro_benefits.dart';

/// Pro for someone who does not have it: what it gives, a line each, and a
/// button to the paywall, which the whole card opens too. The icons stay
/// quiet, since gold ones mean the benefits are already the account's.
///
/// The button promises the free trial only once the store has said this
/// account would get it, and says "See Pro" until then. The store is asked
/// once [ProService.settled] says the account's own state is in, so the two
/// never set the store up at the same time, and again for the next account.
class ProOfferCard extends StatefulWidget {
  const ProOfferCard({super.key, required this.source});

  final ProSource source;

  @override
  State<ProOfferCard> createState() => _ProOfferCardState();
}

class _ProOfferCardState extends State<ProOfferCard> {
  final _settled = ProService.instance.settled;
  int? _trialDays;

  /// Counts the questions, so an answer for an account that has since
  /// signed out is dropped.
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    _settled.addListener(_ask);
    unawaited(_ask());
  }

  @override
  void dispose() {
    _settled.removeListener(_ask);
    super.dispose();
  }

  Future<void> _ask() async {
    final asked = ++_asked;
    final days = _settled.value ? await ProService.instance.trialDays() : null;
    if (!mounted || asked != _asked || days == _trialDays) return;
    setState(() => _trialDays = days);
  }

  void _open() =>
      unawaited(ProPaywallScreen.show(context, source: widget.source));

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final days = _trialDays;
    return AppCard(
      clipChild: true,
      onTap: _open,
      padding: const EdgeInsets.all(AppTheme.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                PhosphorIconsFill.crown,
                size: AppTheme.icon20,
                color: colors.gold,
              ),
              const SizedBox(width: AppTheme.space12),
              Expanded(
                child: Text(
                  t.account.pro.offerTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          for (final benefit in ProBenefit.values)
            Padding(
              padding: const EdgeInsets.only(top: AppTheme.space12),
              child: ProBenefitRow(
                benefit: benefit,
                iconColor: colors.textSecondary,
                brief: true,
              ),
            ),
          const SizedBox(height: AppTheme.space16),
          OutlinedButton(
            key: const ValueKey('proOfferButton'),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.gold,
              side: BorderSide(color: colors.gold),
            ),
            onPressed: _open,
            child: Text(
              days == null
                  ? t.account.pro.see
                  : t.account.pro.paywall.startTrial(days: days),
            ),
          ),
        ],
      ),
    );
  }
}
