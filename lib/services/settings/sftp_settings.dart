import 'setting.dart';

/// Whether the SFTP browser lists dotfiles. The browser's eye button and the
/// switch in Settings are this one setting; the key predates it.
final sftpShowHiddenSetting = Setting.boolean(
  'sftp_show_hidden',
  fallback: false,
);

/// Whether switching a session to files opens the directory its shell is in.
/// Only a session with the agent (or a Windows prompt reporting itself) knows
/// that; any other opens at home either way.
final sftpFollowTerminalSetting = Setting.boolean(
  'sftp_follow_terminal',
  fallback: true,
);

enum SftpSortField { name, size, modified }

/// What the SFTP browser sorts by. Not reported to analytics: it was a plain
/// preference before it was a setting, and a sort is a gesture, not a choice
/// worth counting.
final sftpSortFieldSetting = Setting.option(
  'sftp_sort_field',
  fallback: SftpSortField.name,
  values: SftpSortField.values,
  track: false,
);

final sftpSortDescendingSetting = Setting.boolean(
  'sftp_sort_desc',
  fallback: false,
  track: false,
);

/// Folders starred in the file browser, each as the machine's id and the
/// path: `<id>/home/me/app`. Kept flat, since a setting is compared entry by
/// entry to tell whether it changed.
final sftpFavoritesSetting = Setting.texts('sftp_favorites', track: false);

/// The folders something was last done in, newest first, in the same form.
/// Stays on this device: where one was working is not a preference.
final sftpRecentFoldersSetting = Setting.texts(
  'sftp_recent_folders',
  track: false,
);

/// How many recent folders one machine keeps.
const kSftpRecentFolders = 5;

/// What [setting] holds for the machine [profileId], as paths.
List<String> sftpFoldersOf(Setting<List<String>> setting, String profileId) => [
  for (final entry in setting.value)
    if (entry.startsWith('$profileId/')) entry.substring(profileId.length),
];

/// Stars [path] on [profileId], or takes the star away.
Future<void> toggleSftpFavorite(String profileId, String path) {
  final entry = '$profileId$path';
  final all = sftpFavoritesSetting.value;
  return sftpFavoritesSetting.set(
    all.contains(entry)
        ? [
            for (final other in all)
              if (other != entry) other,
          ]
        : [...all, entry],
  );
}

/// Puts [path] first among the recent folders of [profileId].
Future<void> noteSftpFolder(String profileId, String path) async {
  final entry = '$profileId$path';
  final all = sftpRecentFoldersSetting.value;
  if (all.isNotEmpty && all.first == entry) return;
  var ownLeft = kSftpRecentFolders - 1;
  await sftpRecentFoldersSetting.set([
    entry,
    for (final other in all)
      if (other != entry && (!other.startsWith('$profileId/') || ownLeft-- > 0))
        other,
  ]);
}
