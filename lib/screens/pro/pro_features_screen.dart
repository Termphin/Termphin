import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../theme/theme.dart';
import '../../widgets/account/live_status_card.dart';
import '../../widgets/account/sync_card.dart';
import '../../widgets/pro/pro_benefits.dart';
import '../../widgets/pro/pro_page.dart';
import '../../widgets/settings/notifications_settings_section.dart';
import '../../widgets/settings/pro_devices_list.dart';
import '../../widgets/ui/app_badge.dart';
import '../../widgets/ui/app_card.dart';

/// Everything Termphin Pro adds, for an account that has it, dressed like
/// the paywall that sold it: the same bar with "Termphin Pro" and
/// that it is active, then each feature the way the paywall described it -
/// notifications with Termphin closed, live status and sync - with its
/// controls right under it.
///
/// Live status lives only here. The others also live where they always
/// did - notifications in Settings, sync on the account page - and the
/// controls here are the same ones, so this is where to see and tune all
/// of Pro at once. Only what Pro adds: of notifications the switch for when
/// the app is closed, and not the subscription, which the account page
/// keeps.
class ProFeaturesScreen extends StatefulWidget {
  const ProFeaturesScreen({super.key, this.appVersion});

  /// For the "New" badge on the notifications switch.
  final String? appVersion;

  @override
  State<ProFeaturesScreen> createState() => _ProFeaturesScreenState();
}

class _ProFeaturesScreenState extends State<ProFeaturesScreen> {
  /// The column the paywall reads in, so the two look like one place.
  static const _columnWidth = 480.0;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final hub = t.proHub;
    return ProPage(
      title: hub.title,
      badge: AppBadge(hub.active, tone: BadgeTone.pro),
      inset: AppTheme.space16,
      maxWidth: _columnWidth,
      children: (context) => [
        for (final benefit in ProBenefit.values)
          _Section(benefit: benefit, child: _controls(benefit, t)),
      ],
    );
  }

  /// The switches and links under [benefit] - what to tune of it here. Agents
  /// and commands are notified through the same switch, which sits under the
  /// second of them, so the first has none of its own.
  Widget? _controls(ProBenefit benefit, Translations t) => switch (benefit) {
    ProBenefit.agents => null,
    ProBenefit.commands => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard.fields(
          children: [
            NotifyWhenClosedTiles(
              appVersion: widget.appVersion,
              divided: false,
              icon: PhosphorIconsRegular.bellRinging,
            ),
          ],
        ),
        const ProDevicesList(),
      ],
    ),
    ProBenefit.liveStatus => const LiveStatusCard(),
    ProBenefit.sync => const SyncCard(),
  };
}

/// One Pro benefit: said the way the paywall says it, with its controls
/// right under it, if it has any of its own.
class _Section extends StatelessWidget {
  const _Section({required this.benefit, required this.child});

  final ProBenefit benefit;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: child == null ? AppTheme.space16 : AppTheme.space24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppTheme.space8),
            child: ProBenefitRow(benefit: benefit),
          ),
          if (child case final child?) ...[
            const SizedBox(height: AppTheme.space12),
            child,
          ],
        ],
      ),
    );
  }
}
