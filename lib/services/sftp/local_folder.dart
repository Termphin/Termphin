import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../utils/platform_info.dart';
import 'upload_plan.dart';

/// A folder of this device on its way up: its files, and its folders with the
/// empty ones among them, each named by its path from the folder's own name
/// on.
class LocalFolder {
  const LocalFolder({required this.files, required this.folders});

  final List<LocalUpload> files;
  final List<String> folders;
}

/// Everything in the folder at [path]. Links are left out: what they lead to
/// may be anywhere, or the folder itself.
Future<LocalFolder> readLocalFolder(String path) async {
  final separator = Platform.pathSeparator;
  final root = path.endsWith(separator) && path.length > 1
      ? path.substring(0, path.length - 1)
      : path;
  final name = root.split(separator).last;
  final files = <LocalUpload>[];
  final folders = [name];
  await for (final entry in Directory(
    root,
  ).list(recursive: true, followLinks: false)) {
    final relative = entry.path
        .substring(root.length + 1)
        .split(separator)
        .join('/');
    if (entry is Directory) {
      folders.add('$name/$relative');
    } else if (entry is File) {
      files.add(LocalUpload.file('$name/$relative', entry.path));
    }
  }
  return LocalFolder(files: files, folders: folders);
}

const _channel = MethodChannel('dev.termphin.termphin/folders');

/// Asks for a folder of this device. Null when none was picked.
///
/// A phone lets an app read a picked folder only through the picker that gave
/// it out, never by its path alone, so there the platform side lists it.
Future<LocalFolder?> pickLocalFolder() async {
  if (!isDesktopPlatform) {
    final picked = await _channel.invokeMapMethod<String, Object?>('pick');
    return picked == null ? null : pickedFolder(picked);
  }
  final picked = await FilePicker.pickDirectory();
  return picked == null ? null : readLocalFolder(picked.toFilePath());
}

/// What the platform side answered for a picked folder.
@visibleForTesting
LocalFolder pickedFolder(Map<String, Object?> picked) {
  final name = picked['name']! as String;
  final files = <LocalUpload>[];
  final folders = [name];
  for (final entry
      in (picked['entries']! as List).cast<Map<Object?, Object?>>()) {
    final path = '$name/${entry['path']}';
    if (entry['folder'] == true) {
      folders.add(path);
      continue;
    }
    final uri = entry['uri'] as String;
    files.add(
      LocalUpload(
        name: path,
        open: () =>
            uri.startsWith('/') ? File(uri).openRead() : _readThroughCache(uri),
        length: () async => entry['size'] as int?,
      ),
    );
  }
  return LocalFolder(files: files, folders: folders);
}

/// The file at the content address [uri], which cannot be opened from here:
/// through a copy in the app's cache that goes once it is read.
Stream<List<int>> _readThroughCache(String uri) async* {
  final String path;
  try {
    path = (await _channel.invokeMethod<String>('copyToCache', {'uri': uri}))!;
  } on PlatformException catch (error) {
    throw FileSystemException(error.message ?? 'Cannot read', uri);
  }
  final copy = File(path);
  try {
    yield* copy.openRead();
  } finally {
    await copy.delete().catchError((_) => copy);
  }
}
