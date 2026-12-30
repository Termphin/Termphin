import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../models/pro_source.dart';
import '../../screens/pro/pro_paywall_screen.dart';
import '../../services/pro/pro_service.dart';
import '../../theme/theme.dart';
import '../ui/app_card.dart';
import '../ui/phin_icon.dart';
import 'water_film.dart';

/// Pro for someone who does not have it: a gold Phin, what Pro gives in one
/// line and a small button to the paywall, which the whole card opens too. The
/// button is on the paywall's water, standing still so that scrolling past it
/// costs nothing. With large text it goes under the words, which would be left
/// too narrow beside it.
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
    final text = Theme.of(context).textTheme;
    final days = _trialDays;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final button = WaterButtonGround(
      still: true,
      child: FilledButton(
        key: const ValueKey('proOfferButton'),
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, AppTheme.space40),
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.space14),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: WaterFilm.deep.invisible,
          foregroundColor: WaterFilm.ink,
        ),
        onPressed: _open,
        child: Text(
          days == null
              ? t.account.pro.see
              : t.account.pro.paywall.startTrialShort,
        ),
      ),
    );
    return AppCard(
      onTap: _open,
      padding: const EdgeInsets.fromLTRB(
        AppTheme.space16,
        AppTheme.space14,
        AppTheme.space12,
        AppTheme.space14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const PhinIcon(size: AppTheme.icon28),
              const SizedBox(width: AppTheme.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.account.pro.offerTitle, style: text.titleMedium),
                    const SizedBox(height: AppTheme.space2),
                    Text(
                      t.account.pro.offerBody,
                      style: text.bodySmall?.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (!large) ...[const SizedBox(width: AppTheme.space8), button],
            ],
          ),
          if (large) ...[const SizedBox(height: AppTheme.space12), button],
        ],
      ),
    );
  }
}
