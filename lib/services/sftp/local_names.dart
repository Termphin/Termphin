import '../../utils/platform_info.dart';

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
  final cleaned = isWindowsPlatform
      ? name.replaceAll(_windowsReserved, '_').replaceAll(_windowsTail, '')
      : name.replaceAll(_separators, '_');
  return _onlyDots.hasMatch(cleaned) ? '_' : cleaned;
}
