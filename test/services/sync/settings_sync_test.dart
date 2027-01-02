import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/services/backup/app_preferences_backup.dart';
import 'package:termphin/services/settings/terminal_settings.dart';
import 'package:termphin/services/settings/toolbar_layout.dart';
import 'package:termphin/services/sync/settings_sync.dart';
import 'package:termphin/services/sync/sync_engine.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await terminalSettings.load();
  });

  test('reading the settings for a sync changes none of them, so a sync '
      'never asks for the next one', () async {
    await toolbarSettings.customKeys.set(['ctrl+a']);
    final sync = SettingsSync();
    await sync.readAll();
    var notified = 0;
    final all = Listenable.merge(SettingsSync.listenables);
    void count() => notified++;
    all.addListener(count);
    addTearDown(() => all.removeListener(count));
    await sync.readAll();
    await sync.readAll();
    expect(notified, 0);
  });

  test('the records and the names in them are the ones other devices know, '
      'and what is not listed there stays on the device', () async {
    final exported = {
      for (final key in (await exportTerminalSettings()).keys) 'terminal.$key',
      for (final key in (await exportAppPreferences()).keys) 'app.$key',
    };
    final synced = kSyncedSettingGroups.values.expand((keys) => keys).toList();

    expect(kSyncedSettingGroups.keys, unorderedEquals(_syncedGroups.keys));
    for (final MapEntry(:key, :value) in _syncedGroups.entries) {
      expect(kSyncedSettingGroups[key], unorderedEquals(value), reason: key);
    }
    expect(
      exported.difference(synced.toSet()),
      _deviceSettings,
      reason: 'decide whether a new one follows the account or stays here',
    );
    expect(synced.toSet().difference(exported), isEmpty);
  });

  test('a synced preference reaches another device; a device-only one does '
      'not travel', () async {
    final sync = SettingsSync();
    await terminalSettings.scheme.set('dracula');
    await terminalSettings.fontSize.set(19);

    final records = await sync.readAll();
    final scheme = records.singleWhere((r) => r.id == 'terminal.scheme');
    expect(scheme.data, {'terminal.schemeId': 'dracula'});
    expect(
      records.expand((r) => r.data.keys),
      isNot(contains('terminal.fontSize')),
    );

    SharedPreferences.setMockInitialValues({});
    await terminalSettings.load();
    await SettingsSync().upsert(scheme);

    expect(terminalSettings.scheme.value, 'dracula');
    expect(terminalSettings.fontSize.value, isNot(19));
  });

  test('a preference unchanged here keeps its time, so it does not win '
      'against a change made elsewhere', () async {
    final sync = SettingsSync();
    final first = await sync.readAll();
    final again = await sync.readAll();
    final at = {for (final r in first) r.id: r.updatedAt};

    for (final record in again) {
      expect(record.updatedAt, at[record.id], reason: record.id);
    }
    await terminalSettings.cursorBlink.set(!terminalSettings.cursorBlink.value);
    final changed = (await sync.readAll()).singleWhere(
      (r) => r.id == 'terminal.cursor',
    );
    expect(changed.updatedAt.isAfter(at['terminal.cursor']!), isTrue);
  });

  test('a value the importer normalises keeps the remote time on the next '
      'read, so two versions do not trade it back and forth', () async {
    final remote = DateTime.utc(2020, 1, 2);
    final sync = SettingsSync();
    await sync.upsert(
      SyncRecord(
        kind: kSettingKind,
        id: 'app.dock',
        data: const {
          'app.dockOrder': ['noSuchAction'],
          'app.dockHidden': <String>[],
          'app.dockEnabled': true,
        },
        updatedAt: remote,
      ),
    );

    final dock = (await sync.readAll()).singleWhere((r) => r.id == 'app.dock');
    expect(dock.data['app.dockOrder'], isNot(['noSuchAction']));
    expect(dock.updatedAt, remote);
  });
}

/// What every released version syncs under. A name changed here is a setting
/// that stops reaching devices on an older version.
const _syncedGroups = <String, List<String>>{
  'terminal.scheme': ['terminal.schemeId'],
  'terminal.font': ['terminal.fontFamily', 'terminal.lineHeight'],
  'terminal.cursor': ['terminal.cursorStyle', 'terminal.cursorBlink'],
  'terminal.predictiveEcho': ['terminal.predictiveEcho'],
  'terminal.programNotifications': ['terminal.programNotifications'],
  'terminal.notices': [
    'terminal.finishedNotifications',
    'terminal.quietNotifications',
    'terminal.noticeLines',
  ],
  'terminal.openAppNotices': [
    'terminal.openAppNotices',
    'terminal.openAppNoticeStyle',
  ],
  'terminal.mouseKeyboardGuard': ['terminal.mouseKeyboardGuard'],
  'app.toolbarProfiles': ['app.toolbarProfiles', 'app.toolbarActiveProfile'],
  'app.toolbarCustomKeys': ['app.toolbarCustomKeys'],
  'app.toolbarEnabled': ['app.toolbarEnabled'],
  'app.dock': ['app.dockOrder', 'app.dockHidden', 'app.dockEnabled'],
  'app.themeMode': ['app.themeMode'],
  'app.upload': ['app.uploadDestination', 'app.uploadAutoPaste'],
  'app.remoteAgentEnabled': ['app.remoteAgentEnabled'],
  'app.sftp': [
    'app.sftpShowHidden',
    'app.sftpFollowTerminal',
    'app.sftpSortField',
    'app.sftpSortDescending',
    'app.sftpFavorites',
  ],
  'app.commandSuggestions': ['app.commandSuggestions'],
  'app.agentKeyboard': ['app.agentKeyboard'],
  'app.profileFormMoreOptions': ['app.profileFormMoreOptions'],
  'app.closeToTray': ['app.closeToTray'],
  'app.editor': [
    'app.editorWordWrap',
    'app.editorFontFamily',
    'app.editorLineNumbers',
    'app.editorLineHeight',
    'app.editorTabWidth',
  ],
};

/// Sizes that depend on the device's screen, the scrollback its memory
/// carries, the lock, and where its panes sit.
const _deviceSettings = <String>{
  'terminal.fontSize',
  'terminal.sidePadding',
  'terminal.scrollbackLines',
  'app.toolbarOrder',
  'app.toolbarColumns',
  'app.toolbarRows',
  'app.toolbarPages',
  'app.toolbarButtonHeight',
  'app.sidebarCollapsed',
  'app.bookTerminalRailCollapsed',
  'app.tabBarPosition',
  'app.lockTimeout',
  'app.passwordConfirm',
  'app.editorFontSize',
  'app.showThisComputer',
  'app.showProBell',
};
