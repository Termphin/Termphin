import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../providers/anonymize_provider.dart';
import '../ui/settings_tile.dart';
import 'analytics_settings_tile.dart';
import 'settings_group.dart';

/// What others get to see: whether machine names, hosts and usernames are
/// shown as they are or anonymized, and the consent to analytics.
class PrivacySettingsSection extends ConsumerWidget {
  const PrivacySettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    return SettingsGroup(
      title: t.settings.privacy,
      children: [
        SettingsSwitchTile(
          title: t.settings.anonymize,
          subtitle: t.settings.anonymizeSubtitle,
          value: ref.watch(anonymizeProvider),
          onChanged: ref.read(anonymizeProvider.notifier).setEnabled,
        ),
        const AnalyticsSettingsTile(),
      ],
    );
  }
}
