import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../services/sftp/sftp_service.dart';
import '../../services/sftp/upload_batch.dart';
import '../../services/sftp/upload_plan.dart';
import '../ui/confirm_dialog.dart';

/// Asks before an upload replaces [filename] on the server. True to replace
/// it; false to leave it and skip the file.
Future<bool> confirmUploadOverwrite(BuildContext context, String filename) {
  final t = Translations.of(context);
  return showConfirmDialog(
    context,
    title: t.sftp.overwriteTitle,
    message: t.sftp.overwriteConfirm(filename: filename),
    confirmLabel: t.sftp.overwrite,
    destructive: true,
  );
}

/// Where [files] go in [directory], less the ones the user would rather not
/// overwrite. Nothing when [context] went away while asking.
///
/// Everything is settled before anything is transferred: a question raised
/// mid-transfer would hide behind the progress and arrive too late for a file
/// already being written. In a [scratch] directory names are timestamped
/// instead, so nothing there can collide.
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
  final planned = <PlannedUpload>[];
  for (final (index, file) in files.indexed) {
    if (!scratch && await sftp.exists(paths[index])) {
      if (!context.mounted) return const [];
      if (!await confirmUploadOverwrite(context, file.name)) continue;
    }
    planned.add((file: file, remotePath: paths[index]));
  }
  return planned;
}
