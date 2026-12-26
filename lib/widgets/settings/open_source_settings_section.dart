import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../services/app/project_urls.dart';
import '../ui/clipboard_and_links.dart';
import '../ui/settings_tile.dart';
import 'settings_group.dart';

/// Open source section: the repository to star, the issue tracker, how to
/// contribute and the licence Termphin itself is under.
///
/// The licences of the packages Termphin is built on are with the other legal
/// rows.
class OpenSourceSettingsSection extends StatelessWidget {
  const OpenSourceSettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    void open(String url) => openExternalUrl(context, Uri.parse(url));
    return SettingsGroup(
      title: t.settings.openSource,
      children: [
        SettingsTile(
          title: t.settings.starOnGitHub,
          subtitle: t.settings.starOnGitHubSubtitle,
          trailing: SettingsTileTrailing.external,
          onTap: () => open(ProjectUrls.repository),
        ),
        SettingsTile(
          title: t.settings.issueTracker,
          trailing: SettingsTileTrailing.external,
          onTap: () => open(ProjectUrls.issues),
        ),
        SettingsTile(
          title: t.settings.contribute,
          trailing: SettingsTileTrailing.external,
          onTap: () => open(ProjectUrls.contributing),
        ),
        SettingsTile(
          title: t.settings.sourceLicense,
          value: t.settings.sourceLicenseName,
          trailing: SettingsTileTrailing.external,
          onTap: () => open(ProjectUrls.license),
        ),
      ],
    );
  }
}
