import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/remote_file_commands.dart';
import 'package:termphin/services/ssh/remote_agent_service.dart';

void main() {
  test('PowerShell takes curved quotes for quotes, so they are doubled', () {
    expect(psLiteral("it's"), "'it''s'");
    for (final quote in ['\u2018', '\u2019', '\u201A', '\u201B']) {
      expect(psLiteral('a${quote}b'), "'a$quote${quote}b'");
    }
  });

  test('a backslash never stands inside the quotes, where fish reads it', () {
    expect(shellQuote(r"a\'b"), r"'a'\\''\''b'");
  });

  test('root keeps the old text where nobody else can reach it', () {
    final command = writeAsRootCommand(
      '/home/me/new',
      '/var/www/app.conf',
      size: 3,
      withPassword: true,
    );
    expect(command, contains('mktemp'));
    expect(command, isNot(contains('/var/www/app.conf.')));
  });

  test('what only looks can be stopped too', () {
    for (final command in [
      findCommand('/srv', 'a', showHidden: true),
      folderSizeCommand('/srv'),
    ]) {
      expect(command, contains('read -r _'));
    }
  });

  test('names a folder after the archive', () {
    expect(archiveStem('site.tar.gz'), 'site');
    expect(archiveStem('Site.ZIP'), 'Site');
    expect(isArchive('.zip'), isFalse);
    expect(isArchive('notes.txt'), isFalse);
  });
}
