import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../services/sftp/remote_path.dart';
import '../../services/sftp/sftp_remote_ops.dart';
import '../../services/sftp/sftp_service.dart';
import '../../services/sftp/upload_batch.dart';
import '../../services/sftp/upload_plan.dart';
import '../ui/confirm_dialog.dart';
import 'transfer_conflict_dialog.dart';

/// Asks before a rename replaces [filename] on the server. True to replace
/// it.
Future<bool> confirmOverwrite(BuildContext context, String filename) {
  final t = Translations.of(context);
  return showConfirmDialog(
    context,
    title: t.sftp.overwriteTitle,
    message: t.sftp.overwriteConfirm(filename: filename),
    confirmLabel: t.sftp.overwrite,
    destructive: true,
  );
}

/// What each of [entries] is to be called in [directory]: one that clashes
/// with something there gets another name, or is missing when it is to be
/// skipped. Null when the user would rather do nothing, or [context] went
/// away.
///
/// One question covers every clash, and comes before anything is transferred:
/// asked mid-transfer it would hide behind the progress and arrive too late
/// for a file already being written.
Future<Map<String, String>?> settleUploadClashes(
  BuildContext context, {
  required SftpService sftp,
  required String directory,
  required List<RemoteEntry> entries,
}) async {
  final present = await Future.wait([
    for (final entry in entries)
      sftp.exists(joinRemotePath(directory, entry.name)),
  ]);
  if (!context.mounted) return null;
  final clashes = [
    for (final (i, entry) in entries.indexed)
      if (present[i]) entry,
  ];
  final names = {for (final entry in entries) entry.name: entry.name};
  if (clashes.isEmpty) return names;
  final choice = await askTransferConflict(
    context,
    [for (final entry in clashes) entry.name],
    total: entries.length,
    folder: directory,
    merges: clashes.any((entry) => entry.isDirectory),
  );
  switch (choice) {
    case null:
      return null;
    case ConflictChoice.replace:
      return names;
    case ConflictChoice.skip:
      for (final entry in clashes) {
        names.remove(entry.name);
      }
      return names;
    case ConflictChoice.keepBoth:
      final taken = {...names.values};
      for (final entry in clashes) {
        var name = entry.name;
        do {
          name = nextFreeName(name, taken, isDirectory: entry.isDirectory);
          taken.add(name);
        } while (await sftp.exists(joinRemotePath(directory, name)));
        names[entry.name] = name;
      }
      return context.mounted ? names : null;
  }
}

/// Where [files] go in [directory], with every clash settled at once
/// ([settleUploadClashes]). Nothing when [context] went away while asking.
///
/// In a [scratch] directory names are timestamped instead, so nothing there
/// can collide.
Future<List<PlannedUpload>> planUploads(
  BuildContext context, {
  required SftpService sftp,
  required List<LocalUpload> files,
  required String directory,
  bool scratch = false,
}) async {
  final paths = planUploadPaths(
    fileNames: files.map((file) => file.name),
    directory: directory,
    timestamped: scratch,
  );
  final planned = [
    for (final (index, file) in files.indexed)
      (file: file, remotePath: paths[index]),
  ];
  if (scratch) return planned;
  String nameOf(String path) => path.substring(path.lastIndexOf('/') + 1);
  final names = await settleUploadClashes(
    context,
    sftp: sftp,
    directory: directory,
    entries: [
      for (final upload in planned)
        RemoteEntry(nameOf(upload.remotePath), isDirectory: false),
    ],
  );
  if (names == null) return const [];
  return [
    for (final (:file, :remotePath) in planned)
      if (names[nameOf(remotePath)] case final name?)
        (file: file, remotePath: joinRemotePath(directory, name)),
  ];
}
