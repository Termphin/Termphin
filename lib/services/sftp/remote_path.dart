import '../../utils/sftp_path.dart';
import 'sftp_remote_ops.dart';

/// The breadcrumb segments of [path]: a drive letter followed by its
/// sub-folders on a Windows path (`/C:/Users/me` → `['C:', 'Users', 'me']`),
/// every non-empty component elsewhere.
List<String> remotePathSegments(String path) {
  if (isWindowsSftpPath(path)) {
    final drive = path.substring(1, 3);
    final rest = path.length > 4 ? path.substring(4) : '';
    final parts = rest.split('/').where((p) => p.isNotEmpty).toList();
    return [drive, ...parts];
  }
  return path.split('/').where((p) => p.isNotEmpty).toList();
}

/// [directory] with [name] appended as a child entry.
String joinRemotePath(String directory, String name) {
  if (directory.endsWith('/')) return '$directory$name';
  return '$directory/$name';
}

/// Where tapping the breadcrumb at [index] in [path] goes.
String remoteSegmentPath(String path, int index) {
  final segments = remotePathSegments(path);
  if (isWindowsSftpPath(path)) {
    if (index == 0) return '/${segments[0]}/';
    return '/${segments[0]}/${segments.sublist(1, index + 1).join('/')}';
  }
  return '/${segments.sublist(0, index + 1).join('/')}';
}

/// Where the root breadcrumb in [path] goes: the drive root on a Windows
/// path, `/` elsewhere.
String remoteRootPath(String path) =>
    isWindowsSftpPath(path) ? '/${remotePathSegments(path)[0]}/' : '/';

/// Category of an entry in the SFTP path bar's quick-locations menu.
enum SftpQuickLocationKind { home, drive, folder }

/// One shortcut shown in the SFTP path bar's quick-locations menu.
class SftpQuickLocation {
  const SftpQuickLocation({required this.path, required this.kind});

  final String path;
  final SftpQuickLocationKind kind;
}

final _driveEntryRe = RegExp(r'^[A-Za-z]:$');

const _windowsStandardFolders = [
  'Users',
  'Program Files',
  'ProgramData',
  'Windows',
];

const _macStandardFolders = [
  'Applications',
  'Users',
  'Volumes',
  'Library',
  'tmp',
  'var',
];

const _linuxStandardFolders = [
  'home',
  'etc',
  'var',
  'tmp',
  'opt',
  'srv',
  'mnt',
  'media',
  'usr',
];

/// Canonical locations for the remote server's OS: home first, then drives
/// (enumerated from [rootNames] on Windows, `/` on Unix) and the folders that
/// always exist on that OS.
///
/// When [rootNames] is given from listing `/`, POSIX platforms keep only the
/// standard folders actually present there so minimal or chrooted servers do
/// not show dead shortcuts.
List<SftpQuickLocation> buildSftpQuickLocations({
  String? homePath,
  String? currentPath,
  Iterable<String>? rootNames,
}) {
  final result = <SftpQuickLocation>[];
  void add(String path, SftpQuickLocationKind kind) {
    if (result.any((existing) => sameSftpPath(existing.path, path))) return;
    result.add(SftpQuickLocation(path: path, kind: kind));
  }

  final hasWindowsRoots =
      rootNames != null && rootNames.any(_driveEntryRe.hasMatch);
  final isWindows =
      isWindowsSftpPath(homePath ?? '') ||
      isWindowsSftpPath(currentPath ?? '') ||
      hasWindowsRoots;

  if (homePath != null && homePath.isNotEmpty) {
    add(homePath, SftpQuickLocationKind.home);
  }

  if (isWindows) {
    final drives = <String>[
      if (rootNames != null)
        for (final name in rootNames)
          if (_driveEntryRe.hasMatch(name)) name.toUpperCase(),
    ]..sort();
    if (drives.isEmpty) {
      final probe = isWindowsSftpPath(homePath ?? '')
          ? homePath!
          : (isWindowsSftpPath(currentPath ?? '') ? currentPath! : '/C:/');
      drives.add(probe.substring(1, 3).toUpperCase());
    }
    for (final drive in drives) {
      add('/$drive/', SftpQuickLocationKind.drive);
    }
    final systemDrive = drives.contains('C:') ? 'C:' : drives.first;
    for (final folder in _windowsStandardFolders) {
      add('/$systemDrive/$folder', SftpQuickLocationKind.folder);
    }
    return result;
  }

  add('/', SftpQuickLocationKind.drive);
  final rootSet = rootNames?.toSet();
  final isMac = rootSet != null
      ? rootSet.contains('Applications') &&
            rootSet.contains('Volumes') &&
            rootSet.contains('Users')
      : (homePath ?? currentPath ?? '').startsWith('/Users/');
  final standard = isMac ? _macStandardFolders : _linuxStandardFolders;
  for (final name in standard) {
    if (rootSet != null && !rootSet.contains(name)) continue;
    add('/$name', SftpQuickLocationKind.folder);
  }
  return result;
}
