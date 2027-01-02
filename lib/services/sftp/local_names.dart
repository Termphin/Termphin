import '../../utils/platform_info.dart';
import '../../utils/sftp_path.dart';

final _windowsReserved = RegExp(r'[\x00-\x1f\\/:*?"<>|]');
final _separators = RegExp(r'[\x00/]');
final _onlyDots = RegExp(r'^[. ]*$');
final _windowsTail = RegExp(r'[. ]+$');

/// Whether [name], from a server's listing, names an entry of the folder
/// that was listed. `.` and `..` do not, and neither does anything with a
/// slash in it, which no file system allows: only a server that is after the
/// files of whoever copies them sends one.
bool isEntryName(String name) =>
    name.isNotEmpty &&
    name != '.' &&
    name != '..' &&
    !_separators.hasMatch(name);

/// [name], from a server, as the one path segment it may be on this device.
///
/// A server is free to call a file `../../.config/autostart/x.desktop`, so a
/// name goes through here before it becomes part of a local path, or it picks
/// where the file lands. A name this system can hold is left as it is.
String safeLocalName(String name) {
  if (isWindowsPlatform) return _windowsName(name);
  final cleaned = name.replaceAll(_separators, '_');
  return _onlyDots.hasMatch(cleaned) ? '_' : cleaned;
}

String _windowsName(String name) {
  final cleaned = name
      .replaceAll(_windowsReserved, '_')
      .replaceAll(_windowsTail, '');
  return _onlyDots.hasMatch(cleaned) ? '_' : cleaned;
}

/// Names for what comes from one server and goes to another.
///
/// A name of a Linux server may hold a `\`, which a Windows one reads as the
/// way into another folder, and two that differ only in case are one file
/// there. So on the way to Windows each gets a name Windows can hold, and one
/// of its own in its folder. Anywhere else a name stays as it is.
class NamesForServer {
  final _taken = <String, Set<String>>{};

  /// What [name] is called in [folder] of the server it goes to.
  String take(String folder, String name) {
    if (!isWindowsSftpPath(folder)) return name;
    final taken = _taken[folder.toLowerCase()] ??= {};
    final safe = _windowsName(name);
    final dot = safe.lastIndexOf('.');
    final stem = dot > 0 ? safe.substring(0, dot) : safe;
    final extension = dot > 0 ? safe.substring(dot) : '';
    var free = safe;
    for (var i = 1; !taken.add(free.toLowerCase()); i++) {
      free = '$stem ($i)$extension';
    }
    return free;
  }
}
