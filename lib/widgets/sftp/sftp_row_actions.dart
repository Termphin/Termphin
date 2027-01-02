import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/widgets.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../services/sftp/remote_file_commands.dart';
import '../../utils/file_type.dart';
import 'sftp_shortcuts.dart';

/// What can be done to one row of the listing.
enum SftpFileAction {
  openEditor,
  preview,
  showEnd,
  showInFolder,
  openTerminal,
  download,
  extract,
  copyTo,
  moveTo,
  duplicate,
  rename,
  copyPath,
  compress,
  favorite,
  details,
  delete,
}

/// One entry of a row's menu, drawn by its `⋮` and by the right click alike.
class SftpRowAction {
  const SftpRowAction(
    this.action,
    this.label,
    this.icon, {
    this.shortcut,
    this.destructive = false,
  });

  final SftpFileAction action;
  final String label;
  final IconData icon;
  final SingleActivator? shortcut;
  final bool destructive;
}

/// From here on a file's end is worth reading without the rest of it.
const _longFile = 256 * 1024;

/// What the browser offers for [item], in order.
///
/// [commands] is false on a server that only speaks SFTP, which leaves out
/// what it would have to run. [copies] is whether a copy can go anywhere, here
/// or to another machine. [found] is a row of a search through
/// subfolders: it stands for a file somewhere else, so what would put a copy
/// beside it is left to the folder it is in.
List<SftpRowAction> sftpRowActions(
  Translations t, {
  required SftpName item,
  required bool isFolder,
  required bool commands,
  required bool copies,
  required bool favorite,
  bool found = false,
  bool terminal = false,
}) {
  final name = item.filename;
  final size = item.attr.size ?? 0;
  final preview = isFolder ? null : previewKindOf(name);
  return [
    if (!isFolder) ...[
      SftpRowAction(
        SftpFileAction.openEditor,
        t.sftp.openInEditor,
        PhosphorIconsRegular.pencilSimple,
      ),
      if (preview != null)
        SftpRowAction(SftpFileAction.preview, t.sftp.preview, switch (preview) {
          PreviewKind.image => PhosphorIconsRegular.image,
          PreviewKind.pdf => PhosphorIconsRegular.filePdf,
          PreviewKind.markdown => PhosphorIconsRegular.bookOpenText,
          PreviewKind.video => PhosphorIconsRegular.filmStrip,
          PreviewKind.audio => PhosphorIconsRegular.musicNote,
        }),
      if (preview == null &&
          (size >= _longFile || name.toLowerCase().endsWith('.log')))
        SftpRowAction(
          SftpFileAction.showEnd,
          t.sftp.showEnd,
          PhosphorIconsRegular.arrowLineDown,
        ),
    ],
    if (found)
      SftpRowAction(
        SftpFileAction.showInFolder,
        t.sftp.showInFolder,
        PhosphorIconsRegular.folderOpen,
      ),
    if (isFolder && terminal)
      SftpRowAction(
        SftpFileAction.openTerminal,
        t.sftp.openTerminalHere,
        PhosphorIconsRegular.terminalWindow,
      ),
    SftpRowAction(
      SftpFileAction.download,
      t.sftp.download,
      PhosphorIconsRegular.downloadSimple,
      shortcut: SftpShortcuts.download,
    ),
    if (!found) ...[
      if (!isFolder && commands && isArchive(name))
        SftpRowAction(
          SftpFileAction.extract,
          t.sftp.extractHere,
          PhosphorIconsRegular.fileZip,
        ),
      if (copies)
        SftpRowAction(
          SftpFileAction.copyTo,
          t.sftp.copyTo,
          PhosphorIconsRegular.folders,
          shortcut: SftpShortcuts.copyTo,
        ),
      SftpRowAction(
        SftpFileAction.moveTo,
        t.sftp.moveTo,
        PhosphorIconsRegular.arrowSquareRight,
        shortcut: SftpShortcuts.moveTo,
      ),
      if (commands)
        SftpRowAction(
          SftpFileAction.duplicate,
          t.common.duplicate,
          PhosphorIconsRegular.copySimple,
        ),
      SftpRowAction(
        SftpFileAction.rename,
        t.common.rename,
        PhosphorIconsRegular.textbox,
        shortcut: SftpShortcuts.rename,
      ),
      if (commands)
        SftpRowAction(
          SftpFileAction.compress,
          t.sftp.compress,
          PhosphorIconsRegular.fileZip,
        ),
    ],
    SftpRowAction(
      SftpFileAction.copyPath,
      t.sftp.copyPath,
      PhosphorIconsRegular.copy,
    ),
    if (isFolder)
      SftpRowAction(
        SftpFileAction.favorite,
        favorite ? t.sftp.removeFavorite : t.sftp.addFavorite,
        favorite ? PhosphorIconsFill.star : PhosphorIconsRegular.star,
      ),
    SftpRowAction(
      SftpFileAction.details,
      t.sftp.details,
      PhosphorIconsRegular.info,
    ),
    SftpRowAction(
      SftpFileAction.delete,
      t.common.delete,
      PhosphorIconsRegular.trash,
      shortcut: SftpShortcuts.delete,
      destructive: true,
    ),
  ];
}
