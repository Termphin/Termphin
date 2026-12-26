import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../services/app/legal_urls.dart';
import '../../theme/theme.dart';
import '../ui/clipboard_and_links.dart';
import '../ui/settings_tile.dart';
import 'settings_group.dart';

/// The legal documents and the licences of the packages Termphin is built
/// on; Termphin's own is with the open source rows.
class LegalSettingsSection extends StatelessWidget {
  const LegalSettingsSection({super.key, required this.version});

  /// "1.4.2 (57)", or `null` while it is still loading.
  final String? version;

  /// Flutter collects these from every package that ships a LICENSE file,
  /// so the list stays right on its own as dependencies come and go.
  void _showLicenses(BuildContext context) {
    showLicensePage(
      context: context,
      applicationName: 'Termphin',
      applicationVersion: version,
      applicationIcon: Padding(
        padding: const EdgeInsets.all(AppTheme.space8),
        child: Icon(
          PhosphorIconsFill.terminalWindow,
          size: AppTheme.icon40,
          color: context.colors.primary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    return SettingsGroup(
      title: t.settings.legal,
      children: [
        SettingsTile(
          title: t.settings.privacyPolicy,
          trailing: SettingsTileTrailing.external,
          onTap: () =>
              openExternalUrl(context, Uri.parse(LegalUrls.privacyPolicy)),
        ),
        SettingsTile(
          title: t.settings.terms,
          trailing: SettingsTileTrailing.external,
          onTap: () =>
              openExternalUrl(context, Uri.parse(LegalUrls.termsOfService)),
        ),
        SettingsTile(
          title: t.settings.licenses,
          onTap: () => _showLicenses(context),
        ),
      ],
    );
  }
}
