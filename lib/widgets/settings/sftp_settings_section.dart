import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../screens/settings/editor_settings_screen.dart';
import '../../screens/settings/fast_upload_settings_screen.dart';
import '../../services/settings/editor_settings.dart';
import '../../services/settings/sftp_settings.dart';
import '../../services/settings/terminal_settings.dart';
import '../../services/settings/upload_settings.dart';
import '../../services/sftp/download_location.dart';
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import '../onboarding/whats_new_modal.dart';
import '../ui/app_divider.dart';
import '../ui/app_notifications.dart';
import '../ui/settings_tile.dart';
import 'settings_group.dart';
import 'settings_rows_reveal.dart';

/// The Files settings: where downloads and uploads go, then the file browser
/// and the text editor it opens.
class SftpSettingsSection extends StatefulWidget {
  const SftpSettingsSection({super.key});

  @override
  State<SftpSettingsSection> createState() => _SftpSettingsSectionState();
}

class _SftpSettingsSectionState extends State<SftpSettingsSection> {
  DownloadFolder? _downloadFolder;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final downloadFolder = await DownloadLocation.instance.current();
    if (!mounted) return;
    setState(() {
      _downloadFolder = downloadFolder;
    });
  }

  Future<void> _onPickDownloadFolder() async {
    final t = Translations.of(context);
    try {
      final folder = await DownloadLocation.instance.pick();
      if (folder == null || !mounted) return;
      setState(() => _downloadFolder = folder);
    } on PlatformException {
      if (mounted) {
        AppNotifications.error(context, t.settings.downloadFolderUnavailable);
      }
    }
  }

  Future<void> _onResetDownloadFolder() async {
    await DownloadLocation.instance.clear();
    if (!mounted) return;
    setState(() => _downloadFolder = null);
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final canPick = platformHas(PlatformFeature.downloadFolderPicker);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: t.settings.filesTransfers,
          children: [
            SettingsTile(
              title: t.settings.downloadFolder,
              subtitle: !canPick
                  ? t.settings.downloadFolderIos
                  : (_downloadFolder?.label.isNotEmpty ?? false
                        ? _downloadFolder!.label
                        : t.settings.downloadFolderDefault),
              trailing: canPick
                  ? SettingsTileTrailing.chevron
                  : SettingsTileTrailing.none,
              onTap: canPick ? _onPickDownloadFolder : null,
            ),
            SettingsRowsReveal(
              visible: canPick && _downloadFolder != null,
              children: [
                const AppDivider(),
                SettingsTile(
                  title: t.settings.downloadFolderReset,
                  trailing: SettingsTileTrailing.none,
                  onTap: _onResetDownloadFolder,
                ),
              ],
            ),
            ValueListenableBuilder<UploadDestination>(
              valueListenable: uploadDestinationSetting,
              builder: (context, uploadDestination, _) => SettingsTile(
                title: t.settings.fastUpload,
                titleTrailing: const FeatureInfoButton(
                  key: ValueKey('fastUploadInfo'),
                  explainerId: kFastUploadExplainerId,
                ),
                subtitle: switch (uploadDestination) {
                  UploadDestination.tmp => t.settings.fastUploadNavSubtitleTmp,
                  UploadDestination.currentDirectory =>
                    t.settings.fastUploadNavSubtitleCurrentDir,
                  UploadDestination.ask => t.settings.fastUploadNavSubtitleAsk,
                },
                destination: () => const FastUploadSettingsScreen(),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.space20),
        SettingsGroup(
          title: t.settings.filesBrowser,
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: sftpShowHiddenSetting,
              builder: (context, showHidden, _) => SettingsSwitchTile(
                title: t.settings.sftpShowHidden,
                subtitle: t.settings.sftpShowHiddenSubtitle,
                value: showHidden,
                onChanged: sftpShowHiddenSetting.set,
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: sftpFollowTerminalSetting,
              builder: (context, follow, _) => SettingsSwitchTile(
                title: t.settings.sftpFollowTerminal,
                subtitle: t.settings.sftpFollowTerminalSubtitle,
                value: follow,
                onChanged: sftpFollowTerminalSetting.set,
              ),
            ),
            ListenableBuilder(
              listenable: Listenable.merge([
                editorSettings.fontFamily,
                editorSettings.fontSize,
              ]),
              builder: (context, _) => SettingsTile(
                title: t.settings.textEditor,
                subtitle: t.settings.textEditorSubtitle(
                  font:
                      kTerminalFontLabels[editorSettings.fontFamily.value] ??
                      '',
                  size: editorSettings.fontSize.value.toStringAsFixed(1),
                ),
                destination: () => const EditorSettingsScreen(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
