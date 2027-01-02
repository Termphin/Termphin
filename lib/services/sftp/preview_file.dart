import 'dart:io';

import 'cancel_token.dart';
import 'sftp_service.dart';

const _prefix = 'termphin-preview-';

/// Brings [remotePath] over to look at, as `file` with the ending of [name],
/// in a folder of its own among the temporary ones.
///
/// The folder goes with [dropPreview], or is found here a day later: on a
/// desktop the file is open in another app, which does not say when it is
/// done.
Future<File> fetchPreview(
  SftpService sftp,
  String remotePath, {
  required String name,
  CancelToken? cancel,
  void Function(int received, int? total)? onProgress,
  Directory? within,
}) async {
  final parent = within ?? Directory.systemTemp;
  await _dropOld(parent);
  final folder = await parent.createTemp(_prefix);
  final dot = name.lastIndexOf('.');
  final ending = dot < 0 ? '' : name.substring(dot).toLowerCase();
  final file = File(
    '${folder.path}${Platform.pathSeparator}file'
    '${RegExp(r'^\.[a-z0-9]+$').hasMatch(ending) ? ending : ''}',
  );
  try {
    await sftp.downloadFile(
      remotePath,
      file.path,
      cancel: cancel,
      onProgress: onProgress,
    );
    return file;
  } catch (_) {
    await dropPreview(file);
    rethrow;
  }
}

/// Deletes a file of [fetchPreview] and its folder.
Future<void> dropPreview(File file) async {
  try {
    await file.parent.delete(recursive: true);
  } on FileSystemException {
    return;
  }
}

Future<void> _dropOld(Directory parent) async {
  final old = DateTime.now().subtract(const Duration(days: 1));
  try {
    await for (final entry in parent.list(followLinks: false)) {
      if (entry is! Directory) continue;
      if (!entry.path.split(Platform.pathSeparator).last.startsWith(_prefix)) {
        continue;
      }
      if ((await entry.stat()).modified.isBefore(old)) {
        await dropPreview(File('${entry.path}${Platform.pathSeparator}file'));
      }
    }
  } on FileSystemException {
    return;
  }
}
