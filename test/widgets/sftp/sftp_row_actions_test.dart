import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/widgets/sftp/sftp_row_actions.dart';

import '../../support/sftp_fakes.dart';

void main() {
  final t = AppLocale.en.buildSync();

  List<SftpFileAction> actions(
    SftpName item, {
    bool isFolder = false,
    bool commands = true,
    bool copies = true,
    bool found = false,
    bool terminal = true,
  }) => [
    for (final entry in sftpRowActions(
      t,
      item: item,
      isFolder: isFolder,
      commands: commands,
      copies: copies,
      favorite: false,
      found: found,
      terminal: terminal,
    ))
      entry.action,
  ];

  test('a folder is downloaded, never edited', () {
    final folder = actions(sftpDir('app'), isFolder: true);

    expect(
      folder,
      containsAll([
        SftpFileAction.download,
        SftpFileAction.openTerminal,
        SftpFileAction.favorite,
      ]),
    );
    expect(folder, isNot(contains(SftpFileAction.openEditor)));
    expect(folder, isNot(contains(SftpFileAction.showEnd)));
  });

  test('the end is offered where the whole is too much', () {
    expect(
      actions(sftpFile('syslog', size: 300 * 1024)),
      contains(SftpFileAction.showEnd),
    );
    expect(actions(sftpFile('app.LOG')), contains(SftpFileAction.showEnd));
    expect(
      actions(sftpFile('notes.txt')),
      isNot(contains(SftpFileAction.showEnd)),
    );
    expect(
      actions(sftpFile('film.mp4', size: 300 << 20)),
      isNot(contains(SftpFileAction.showEnd)),
    );
  });

  test('what has a preview offers it, what is packed is unpacked', () {
    for (final name in ['a.pdf', 'a.mp4', 'README.md', 'a.png', 'a.mp3']) {
      expect(
        actions(sftpFile(name)),
        contains(SftpFileAction.preview),
        reason: name,
      );
    }
    expect(actions(sftpFile('a.txt')), isNot(contains(SftpFileAction.preview)));
    expect(actions(sftpFile('a.tar.gz')), contains(SftpFileAction.extract));
    expect(actions(sftpFile('a.txt')), isNot(contains(SftpFileAction.extract)));
    expect(
      actions(sftpDir('a.zip'), isFolder: true),
      isNot(contains(SftpFileAction.extract)),
    );
  });

  test('without commands only what SFTP does itself is left', () {
    final left = actions(sftpFile('a.zip'), commands: false, copies: false);

    for (final gone in [
      SftpFileAction.extract,
      SftpFileAction.compress,
      SftpFileAction.duplicate,
      SftpFileAction.copyTo,
    ]) {
      expect(left, isNot(contains(gone)));
    }
    expect(left, contains(SftpFileAction.moveTo));
    expect(
      actions(sftpFile('a.zip'), commands: false),
      contains(SftpFileAction.copyTo),
      reason: 'another machine is connected to copy to',
    );
  });

  test('a row found further down can be shown, read and deleted', () {
    final found = actions(sftpFile('deep/a.zip'), found: true);

    expect(
      found,
      containsAll([
        SftpFileAction.showInFolder,
        SftpFileAction.openEditor,
        SftpFileAction.download,
        SftpFileAction.delete,
      ]),
    );
    for (final gone in [
      SftpFileAction.rename,
      SftpFileAction.moveTo,
      SftpFileAction.extract,
      SftpFileAction.compress,
    ]) {
      expect(found, isNot(contains(gone)));
    }
  });
}
