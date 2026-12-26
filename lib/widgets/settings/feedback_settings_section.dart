import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../screens/settings/error_reports_screen.dart';
import '../../services/app/manual_urls.dart';
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import '../ui/clipboard_and_links.dart';
import '../ui/settings_tile.dart';
import 'manual_link.dart';
import 'settings_group.dart';

/// Help: the manual, then email and the error reports to send with a bug. The issue tracker sits in the open source section.
class FeedbackSettingsSection extends StatelessWidget {
  const FeedbackSettingsSection({super.key});

  /// Opens the device's mail app with the address and subject already
  /// filled in - no in-app form, no backend to receive it.
  Future<void> _sendFeedback(
    BuildContext context, {
    required bool isBug,
  }) async {
    final uri = Uri(
      scheme: 'mailto',
      path: 'contact@termphin.dev',
      queryParameters: {
        'subject': isBug ? 'Termphin bug report' : 'Termphin feedback',
      },
    );
    await openExternalUrl(
      context,
      uri,
      failureMessage: t.settings.feedbackEmailFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          children: [
            SettingsTile(
              title: t.settings.manual,
              subtitle: t.settings.manualSubtitle,
              trailing: platformHas(PlatformFeature.embeddedWebView)
                  ? SettingsTileTrailing.chevron
                  : SettingsTileTrailing.external,
              onTap: () => openManual(context, ManualPage.home),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.space20),
        SettingsGroup(
          title: t.settings.feedback,
          children: [
            SettingsTile(
              title: t.settings.sendFeedback,
              subtitle: t.settings.sendFeedbackSubtitle,
              trailing: SettingsTileTrailing.external,
              onTap: () => _sendFeedback(context, isBug: false),
            ),
            SettingsTile(
              title: t.settings.reportBug,
              subtitle: t.settings.reportBugSubtitle,
              trailing: SettingsTileTrailing.external,
              onTap: () => _sendFeedback(context, isBug: true),
            ),
            SettingsTile(
              title: t.settings.errorReports,
              subtitle: t.settings.errorReportsSubtitle,
              destination: () => const ErrorReportsScreen(),
            ),
          ],
        ),
      ],
    );
  }
}
