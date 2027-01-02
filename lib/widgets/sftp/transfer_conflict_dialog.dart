import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../services/sftp/sftp_remote_ops.dart';
import '../../utils/sftp_path.dart';
import '../ui/app_dialog.dart';

/// Asks how to settle the [conflicts] a copy or move into [folder] found,
/// out of [total] entries being transferred. Null if dismissed without a
/// choice. [merges] says that replacing a folder leaves what else is in it,
/// as an upload does.
Future<ConflictChoice?> askTransferConflict(
  BuildContext context,
  List<String> conflicts, {
  required int total,
  required String folder,
  bool merges = false,
}) {
  final t = Translations.of(context);
  final folderName = sftpPathToDisplay(folder);
  return showChoiceDialog<ConflictChoice>(
    context,
    title: t.sftp.conflictTitle,
    message: conflicts.length == 1
        ? t.sftp.conflictOne(name: conflicts.single, folder: folderName)
        : t.sftp.conflictMany(
            count: conflicts.length,
            total: total,
            folder: folderName,
          ),
    choices: [
      DialogChoice(
        value: ConflictChoice.keepBoth,
        label: t.sftp.conflictKeepBoth,
        hint: t.sftp.conflictKeepBothHint,
        icon: PhosphorIconsRegular.copy,
      ),
      DialogChoice(
        value: ConflictChoice.skip,
        label: t.sftp.conflictSkip,
        hint: t.sftp.conflictSkipHint,
        icon: PhosphorIconsRegular.skipForward,
      ),
      DialogChoice(
        value: ConflictChoice.replace,
        label: t.sftp.conflictReplace,
        hint: merges ? t.sftp.conflictMergeHint : t.sftp.conflictReplaceHint,
        icon: PhosphorIconsRegular.swap,
        destructive: true,
      ),
    ],
  );
}
