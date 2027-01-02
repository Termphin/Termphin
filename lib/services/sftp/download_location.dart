import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../utils/platform_info.dart';

const kDownloadFolderUriPrefsKey = 'download_folder_uri';
const kDownloadFolderLabelPrefsKey = 'download_folder_label';

/// A folder the user picked through the Android document picker, held as a
/// persisted tree URI. Nothing but the URI is stored - a path would be
/// meaningless on Android 11+, where the app has no filesystem access to
/// anything outside its own sandbox.
///
/// On a desktop the same field holds a plain directory path: there is no
/// sandbox to ask, and the label is the path itself.
class DownloadFolder {
  const DownloadFolder({required this.uri, required this.label});

  final String uri;

  /// What the picker calls the folder, so Settings can name it without
  /// re-deriving anything from the URI.
  final String label;
}

/// The folder a desktop picker answered with, as a path: it hands back a
/// `file` URI there. Null when nothing was picked, or for an answer that is
/// not a file URI, which no folder on this computer could be.
@visibleForTesting
String? desktopFolderPath(Uri? picked) {
  if (picked == null || !picked.isScheme('file')) return null;
  final path = picked.toFilePath();
  return path.isEmpty ? null : path;
}

/// Where SFTP downloads land. Unset means the platform Downloads folder, which
/// needs no permission on any Android this app supports.
class DownloadLocation {
  DownloadLocation._();

  static final instance = DownloadLocation._();

  static const _channel = MethodChannel('dev.termphin.termphin/downloads');

  DownloadFolder? _folder;
  bool _loaded = false;

  /// The chosen folder, or null for the system Downloads folder. The stored
  /// grant is verified once per launch: the user can revoke it from system
  /// settings, and a folder that cannot be written to any more is worse than
  /// no setting at all.
  Future<DownloadFolder?> current() async {
    if (_loaded) return _folder;
    final DownloadFolder? stored;
    try {
      stored = await (_lookup ??= _stored());
    } finally {
      _lookup = null;
    }
    if (_loaded) return _folder;
    _loaded = true;
    return _folder = stored;
  }

  /// The one lookup under way, which everybody who asks meanwhile waits for:
  /// files saved side by side all ask at the start.
  Future<DownloadFolder?>? _lookup;

  Future<DownloadFolder?> _stored() async {
    final prefs = await SharedPreferences.getInstance();
    final uri = prefs.getString(kDownloadFolderUriPrefsKey);
    if (uri == null) return null;
    if (!await _hasAccess(uri)) {
      await prefs.remove(kDownloadFolderUriPrefsKey);
      await prefs.remove(kDownloadFolderLabelPrefsKey);
      return null;
    }
    return DownloadFolder(
      uri: uri,
      label: prefs.getString(kDownloadFolderLabelPrefsKey) ?? '',
    );
  }

  /// Opens the system folder picker. Returns null when the user backs out.
  Future<DownloadFolder?> pick() async {
    final DownloadFolder folder;
    if (isDesktopPlatform) {
      final path = desktopFolderPath(await FilePicker.pickDirectory());
      if (path == null) return null;
      folder = DownloadFolder(uri: path, label: path);
    } else if (isAndroidPlatform) {
      final result = await _channel.invokeMapMethod<String, String>(
        'pickDownloadFolder',
      );
      if (result == null) return null;
      folder = DownloadFolder(
        uri: result['uri']!,
        label: result['label'] ?? '',
      );
    } else {
      return null;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kDownloadFolderUriPrefsKey, folder.uri);
    await prefs.setString(kDownloadFolderLabelPrefsKey, folder.label);
    _folder = folder;
    _loaded = true;
    return folder;
  }

  /// Back to the system Downloads folder, handing the grant back so the folder
  /// stops showing up in the app's persisted permissions. Nothing is left to
  /// release when the platform refuses the call.
  Future<void> clear() async {
    final folder = _folder ?? await current();
    if (folder != null && isAndroidPlatform) {
      try {
        await _channel.invokeMethod('releaseDownloadFolder', {
          'treeUri': folder.uri,
        });
      } on PlatformException catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(kDownloadFolderUriPrefsKey);
    await prefs.remove(kDownloadFolderLabelPrefsKey);
    _folder = null;
    _loaded = true;
  }

  /// Drops a setting the platform no longer honours - called when a save comes
  /// back saying the grant is gone, so the next download uses Downloads instead
  /// of failing the same way.
  Future<void> forget() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(kDownloadFolderUriPrefsKey);
    await prefs.remove(kDownloadFolderLabelPrefsKey);
    _folder = null;
    _loaded = true;
  }

  /// Drops the cached lookup so the next call re-reads preferences.
  @visibleForTesting
  void invalidateCache() {
    _loaded = false;
    _folder = null;
    _lookup = null;
    _ownDownloads = null;
  }

  /// Where a desktop download lands: the chosen folder, else the user's own
  /// Downloads folder, else `Downloads` in the home folder.
  ///
  /// A Linux session without XDG user directories - no `user-dirs.dirs`, as
  /// on a server or a bare window manager - reports neither Downloads nor
  /// Documents, and asking for the latter throws; the home folder is always
  /// there, and `~/Downloads` is where every other app puts files then.
  Future<Directory> desktopTarget() async {
    final folder = await current();
    if (folder != null) return Directory(folder.uri);
    return _ownDownloads ??= await _findOwnDownloads();
  }

  /// The answer of [_findOwnDownloads], kept because on Linux finding it starts
  /// a program, far too slow to do again for every file of a folder.
  Directory? _ownDownloads;

  @visibleForTesting
  Future<Directory?> Function() findDownloads = getDownloadsDirectory;

  Future<Directory> _findOwnDownloads() async {
    try {
      final downloads = await findDownloads();
      if (downloads != null) return downloads;
    } catch (_) {}
    final home =
        Platform.environment[isWindowsPlatform ? 'USERPROFILE' : 'HOME'];
    if (home != null && home.isNotEmpty) return Directory('$home/Downloads');
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}/Downloads');
  }

  Future<bool> _hasAccess(String uri) async {
    if (isDesktopPlatform) return Directory(uri).exists();
    if (!isAndroidPlatform) return false;
    try {
      return await _channel.invokeMethod<bool>('hasDownloadFolderAccess', {
            'treeUri': uri,
          }) ??
          false;
    } on PlatformException catch (_) {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
