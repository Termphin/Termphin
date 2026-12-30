import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../utils/platform_info.dart';

/// Writes [bytes] to [path] as a file only its owner can read.
///
/// The permissions go on before the content, so at no moment is it readable
/// by others under the umask's. A file system without them (a FAT stick) is
/// written all the same: the user picked it.
Future<void> writePrivateFile(String path, Uint8List bytes) async {
  final file = File(path);
  await file.writeAsBytes(const [], flush: true);
  if (!isWindowsPlatform) await Process.run('chmod', ['600', path]);
  await file.writeAsBytes(bytes, flush: true);
}

/// Asks where to save [bytes] and writes them there, readable by their owner
/// alone on a computer whose files are open to other accounts by default.
/// Null when nothing was picked.
Future<Uri?> savePrivateFile({
  required String dialogTitle,
  required String fileName,
  required Uint8List bytes,
}) async {
  final here = isDesktopPlatform && !isWindowsPlatform;
  final path = await FilePicker.saveFile(
    dialogTitle: dialogTitle,
    fileName: fileName,
    bytes: here ? Uint8List(0) : bytes,
  );
  if (path != null && here) await writePrivateFile(path.toFilePath(), bytes);
  return path;
}
