import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../providers/profiles_provider.dart';
import '../../screens/settings/release_notes_screen.dart';
import '../../services/analytics/analytics_service.dart';
import '../../services/app/review_prompt_service.dart';
import '../../utils/platform_info.dart';
import '../ui/app_notifications.dart';
import '../ui/section_navigator.dart';
import '../ui/settings_tile.dart';
import 'settings_group.dart';

/// About section: the app's version and that of the agent it puts on servers,
/// the release notes and rating the app.
class AboutSettingsSection extends ConsumerWidget {
  const AboutSettingsSection({super.key, required this.version});

  /// "1.4.2 (57)", or `null` while [PackageInfo] is still loading.
  final String? version;

  void _showReleaseNotes(BuildContext context) {
    pushAppPage<void>(
      context,
      window: true,
      title: Translations.of(context).settings.releaseNotes,
      builder: (_) => const ReleaseNotesScreen(),
    );
  }

  /// Straight to the store listing, not Play's in-app dialog - that one is
  /// quota'd and silently does nothing most of the time, which is wrong for a
  /// row the user deliberately tapped.
  Future<void> _rateApp(BuildContext context) async {
    unawaited(
      AnalyticsService.instance.capture(AnalyticsEvent.reviewStoreOpened),
    );
    final t = Translations.of(context);
    try {
      await ReviewPromptService.instance.openStoreListing();
    } catch (_) {
      if (context.mounted) {
        AppNotifications.error(
          context,
          isIOSPlatform
              ? t.settings.rateAppFailedIos
              : isWindowsPlatform
              ? t.settings.rateAppFailedWindows
              : t.settings.rateAppFailed,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final agentVersion = ref.watch(bundledAgentVersionProvider).value;
    return SettingsGroup(
      children: [
        SettingsTile(
          title: 'Termphin',
          value: version,
          trailing: SettingsTileTrailing.none,
        ),
        if (agentVersion != null)
          SettingsTile(
            title: t.settings.agentSheetTitle,
            value: agentVersion,
            trailing: SettingsTileTrailing.none,
          ),
        SettingsTile(
          title: t.settings.releaseNotes,
          onTap: () => _showReleaseNotes(context),
        ),
        if (ReviewPromptService.instance.canOpenStoreListing)
          SettingsTile(
            title: t.settings.rateApp,
            trailing: SettingsTileTrailing.external,
            onTap: () => _rateApp(context),
          ),
      ],
    );
  }
}
