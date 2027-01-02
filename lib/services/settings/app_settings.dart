import '../backup/export_service.dart';
import '../backup/form_factor_settings.dart';
import '../completion/command_completion.dart';
import '../ssh/ssh_session_manager.dart';
import '../terminal/front_program.dart';
import 'action_dock_settings.dart';
import 'anonymize_setting.dart';
import 'desktop_settings.dart';
import 'editor_settings.dart';
import 'floating_dock_settings.dart';
import 'lock_settings.dart';
import 'pro_settings.dart';
import 'profile_form_settings.dart';
import 'setting.dart';
import 'sftp_settings.dart';
import 'sidebar_settings.dart';
import 'tab_bar_settings.dart';
import 'terminal_settings.dart';
import 'theme_settings.dart';
import 'toolbar_layout.dart';
import 'upload_settings.dart';

/// One thing the app persists, and where it goes from this device.
///
/// A setting the backup carries is in one of its [BackupSection]s. It follows
/// the account to every device when it also has a [syncGroup], and stays with
/// this one otherwise.
class StoredSetting {
  const StoredSetting._(
    this.setting, {
    this.section,
    this.names = const [],
    this.syncGroup,
    this.byFormFactor = false,
    this.accept,
  });

  StoredSetting.terminal(
    Setting<Object?> setting,
    String name, {
    String? syncGroup,
    bool byFormFactor = false,
  }) : this._(
         setting,
         section: BackupSection.terminal,
         names: [name],
         syncGroup: syncGroup,
         byFormFactor: byFormFactor,
       );

  StoredSetting.app(
    Setting<Object?> setting,
    String name, {
    String? syncGroup,
    bool byFormFactor = false,
    bool Function(Object? raw)? accept,
  }) : this._(
         setting,
         section: BackupSection.app,
         names: [name],
         syncGroup: syncGroup,
         byFormFactor: byFormFactor,
         accept: accept,
       );

  /// A setting the backup spreads over several [names], written and read by
  /// hand in `app_preferences_backup.dart`.
  const StoredSetting.toolbar(
    Setting<Object?> setting,
    List<String> names, {
    String? syncGroup,
  }) : this._(
         setting,
         section: BackupSection.app,
         names: names,
         syncGroup: syncGroup,
       );

  /// Device state no backup carries: a gesture's leftovers, a demo switch,
  /// the backup's own bookkeeping.
  const StoredSetting.local(Setting<Object?> setting) : this._(setting);

  final Setting<Object?> setting;
  final BackupSection? section;

  /// The fields of [section] the setting is kept under. These and the sync
  /// groups are what other devices and old backup files know the setting by,
  /// so neither can be renamed.
  final List<String> names;

  /// The sync record the setting travels in. Settings share one when they
  /// only mean something together - a font with its line height.
  final String? syncGroup;

  /// Whether a phone and a desktop each keep their own value in the backup.
  final bool byFormFactor;

  /// Turns away a backed-up value the setting would otherwise fall back from.
  final bool Function(Object? raw)? accept;

  /// [names] the way sync spells them: `terminal.schemeId`.
  Iterable<String> get syncNames =>
      names.map((name) => '${section!.name}.$name');
}

/// Everything the app persists, the only such list: what is loaded at start,
/// what a backup carries and what sync sends all come from here. A setting
/// left out reads as its default forever.
///
/// Settings kept on the device are sizes that depend on its screen, the
/// scrollback its memory carries, the lock, and where its panes sit.
final List<StoredSetting> kStoredSettings = [
  StoredSetting.terminal(
    terminalSettings.scheme,
    'schemeId',
    syncGroup: 'terminal.scheme',
  ),
  StoredSetting.terminal(
    terminalSettings.fontFamily,
    'fontFamily',
    syncGroup: 'terminal.font',
    byFormFactor: true,
  ),
  StoredSetting.terminal(
    terminalSettings.lineHeight,
    'lineHeight',
    syncGroup: 'terminal.font',
    byFormFactor: true,
  ),
  StoredSetting.terminal(
    terminalSettings.fontSize,
    'fontSize',
    byFormFactor: true,
  ),
  StoredSetting.terminal(
    terminalSettings.sidePadding,
    'sidePadding',
    byFormFactor: true,
  ),
  StoredSetting.terminal(
    terminalSettings.cursorStyle,
    'cursorStyle',
    syncGroup: 'terminal.cursor',
  ),
  StoredSetting.terminal(
    terminalSettings.cursorBlink,
    'cursorBlink',
    syncGroup: 'terminal.cursor',
  ),
  StoredSetting.terminal(
    terminalSettings.predictiveEcho,
    'predictiveEcho',
    syncGroup: 'terminal.predictiveEcho',
  ),
  StoredSetting.terminal(terminalSettings.scrollbackLines, 'scrollbackLines'),
  StoredSetting.terminal(
    terminalSettings.programNotifications,
    'programNotifications',
    syncGroup: 'terminal.programNotifications',
  ),
  StoredSetting.terminal(
    terminalSettings.finishedNotifications,
    'finishedNotifications',
    syncGroup: 'terminal.notices',
  ),
  StoredSetting.terminal(
    terminalSettings.quietNotifications,
    'quietNotifications',
    syncGroup: 'terminal.notices',
  ),
  StoredSetting.terminal(
    terminalSettings.noticeLines,
    'noticeLines',
    syncGroup: 'terminal.notices',
  ),
  StoredSetting.terminal(
    terminalSettings.openAppNotices,
    'openAppNotices',
    syncGroup: 'terminal.openAppNotices',
  ),
  StoredSetting.terminal(
    terminalSettings.openAppNoticeStyle,
    'openAppNoticeStyle',
    syncGroup: 'terminal.openAppNotices',
  ),
  StoredSetting.terminal(
    terminalSettings.mouseKeyboardGuard,
    'mouseKeyboardGuard',
    syncGroup: 'terminal.mouseKeyboardGuard',
  ),
  StoredSetting.toolbar(toolbarSettings.layout, const [
    'toolbarOrder',
    'toolbarColumns',
    'toolbarRows',
    'toolbarPages',
    'toolbarButtonHeight',
  ]),
  StoredSetting.toolbar(toolbarSettings.profiles, const [
    'toolbarProfiles',
    'toolbarActiveProfile',
  ], syncGroup: 'app.toolbarProfiles'),
  StoredSetting.app(
    toolbarSettings.customKeys,
    'toolbarCustomKeys',
    syncGroup: 'app.toolbarCustomKeys',
  ),
  StoredSetting.app(
    toolbarSettings.enabled,
    'toolbarEnabled',
    syncGroup: 'app.toolbarEnabled',
  ),
  StoredSetting.app(
    actionDockSettings.order,
    'dockOrder',
    syncGroup: 'app.dock',
  ),
  StoredSetting.app(
    actionDockSettings.hidden,
    'dockHidden',
    syncGroup: 'app.dock',
  ),
  StoredSetting.app(
    floatingDockSettings.enabled,
    'dockEnabled',
    syncGroup: 'app.dock',
  ),
  StoredSetting.local(floatingDockSettings.side),
  StoredSetting.local(floatingDockSettings.verticalFraction),
  StoredSetting.app(themeModeSetting, 'themeMode', syncGroup: 'app.themeMode'),
  StoredSetting.app(
    uploadDestinationSetting,
    'uploadDestination',
    syncGroup: 'app.upload',
  ),
  StoredSetting.app(
    uploadAutoPasteSetting,
    'uploadAutoPaste',
    syncGroup: 'app.upload',
  ),
  StoredSetting.app(
    remoteAgentSetting,
    'remoteAgentEnabled',
    syncGroup: 'app.remoteAgentEnabled',
  ),
  StoredSetting.app(sidebarCollapsedSetting, 'sidebarCollapsed'),
  StoredSetting.app(
    bookTerminalRailCollapsedSetting,
    'bookTerminalRailCollapsed',
  ),
  StoredSetting.local(sidebarWidthSetting),
  StoredSetting.app(
    profileFormMoreOptionsSetting,
    'profileFormMoreOptions',
    syncGroup: 'app.profileFormMoreOptions',
  ),
  StoredSetting.app(
    sftpShowHiddenSetting,
    'sftpShowHidden',
    syncGroup: 'app.sftp',
  ),
  StoredSetting.app(
    sftpFollowTerminalSetting,
    'sftpFollowTerminal',
    syncGroup: 'app.sftp',
  ),
  StoredSetting.app(
    sftpSortFieldSetting,
    'sftpSortField',
    syncGroup: 'app.sftp',
  ),
  StoredSetting.app(
    sftpSortDescendingSetting,
    'sftpSortDescending',
    syncGroup: 'app.sftp',
  ),
  StoredSetting.app(
    sftpFavoritesSetting,
    'sftpFavorites',
    syncGroup: 'app.sftp',
  ),
  StoredSetting.local(sftpRecentFoldersSetting),
  StoredSetting.app(
    commandSuggestionsSetting,
    'commandSuggestions',
    syncGroup: 'app.commandSuggestions',
  ),
  StoredSetting.app(
    agentKeyboardSetting,
    'agentKeyboard',
    syncGroup: 'app.agentKeyboard',
  ),
  StoredSetting.app(tabBarPositionSetting, 'tabBarPosition'),
  StoredSetting.app(lockTimeoutSetting, 'lockTimeout'),
  StoredSetting.app(passwordConfirmSetting, 'passwordConfirm'),
  StoredSetting.app(
    closeToTraySetting,
    'closeToTray',
    syncGroup: 'app.closeToTray',
  ),
  StoredSetting.app(showThisComputerSetting, 'showThisComputer'),
  StoredSetting.app(showProBellSetting, 'showProBell'),
  StoredSetting.app(
    editorSettings.wordWrap,
    'editorWordWrap',
    syncGroup: 'app.editor',
  ),
  StoredSetting.app(
    editorSettings.fontFamily,
    'editorFontFamily',
    syncGroup: 'app.editor',
    byFormFactor: true,
    accept: kTerminalFontLabels.containsKey,
  ),
  StoredSetting.app(
    editorSettings.lineNumbers,
    'editorLineNumbers',
    syncGroup: 'app.editor',
  ),
  StoredSetting.app(
    editorSettings.lineHeight,
    'editorLineHeight',
    syncGroup: 'app.editor',
    byFormFactor: true,
  ),
  StoredSetting.app(
    editorSettings.tabWidth,
    'editorTabWidth',
    syncGroup: 'app.editor',
  ),
  StoredSetting.app(
    editorSettings.fontSize,
    'editorFontSize',
    byFormFactor: true,
  ),
  StoredSetting.local(anonymizeSetting),
  StoredSetting.local(lastBackupAtSetting),
];

/// Reads every stored preference into memory, once, before the first frame.
///
/// Doing it up front is what lets the rest of the app treat a [Setting] as a
/// plain value: a screen reads `.value` instead of awaiting a load, and there
/// is no window where the terminal is painted in the default scheme and then
/// repainted a frame later in the real one.
Future<void> loadAppSettings() async {
  await Future.wait([
    pinLegacyUploadDestination(),
    pinLegacyMouseKeyboardGuard(),
  ]);
  await Future.wait([
    for (final stored in kStoredSettings) stored.setting.load(),
  ]);
}
