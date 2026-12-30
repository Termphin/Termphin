import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/remote_shell.dart';
import 'package:termphin/services/sftp/upload_plan.dart';

void main() {
  group('TypingCounter', () {
    test('counts keys', () {
      final typing = TypingCounter();
      typing.hear('ls'.codeUnits);
      expect(typing.serial, 1);
    });

    test('a focus report or a cursor position reply is not typing', () {
      final typing = TypingCounter();
      typing.hear('\x1b[I'.codeUnits);
      typing.hear('\x1b[O'.codeUnits);
      typing.hear('\x1b[12;5R'.codeUnits);
      expect(typing.serial, 0);
    });
  });

  group('sanitizedUploadName', () {
    test('collapses anything that would split into extra arguments', () {
      expect(
        sanitizedUploadName('my report (final).txt'),
        'my_report_final_.txt',
      );
    });

    test('keeps letters of every script', () {
      expect(sanitizedUploadName('żółty plik.txt'), 'żółty_plik.txt');
      expect(sanitizedUploadName('文件 (1).txt'), '文件_1_.txt');
      expect(sanitizedUploadName(r'a$(rm)`b`;c.txt'), 'a_rm_b_c.txt');
    });

    test('a long name in another script still fits a file system', () {
      final result = sanitizedUploadName('${'文' * 120}.txt');
      expect(utf8.encode(result).length, lessThanOrEqualTo(200));
      expect(result, endsWith('文.txt'));
    });

    test('keeps the tail of a very long name', () {
      final name = '${'a' * 200}.log';
      final result = sanitizedUploadName(name);
      expect(result.length, 120);
      expect(result.endsWith('.log'), isTrue);
    });
  });

  group('planUploadPaths', () {
    final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);

    test('drops files straight into the directory when not timestamped', () {
      expect(
        planUploadPaths(
          fileNames: ['a.txt', 'b.txt'],
          directory: '/home/tester',
          timestamped: false,
        ),
        ['/home/tester/a.txt', '/home/tester/b.txt'],
      );
    });

    test('timestamps for the scratch directory', () {
      expect(
        planUploadPaths(
          fileNames: ['a.txt'],
          directory: '/tmp',
          timestamped: true,
          now: now,
        ),
        ['/tmp/1700000000000_a.txt'],
      );
    });

    test('tolerates a trailing slash on the directory', () {
      expect(
        planUploadPaths(
          fileNames: ['a.txt'],
          directory: '/tmp/',
          timestamped: false,
        ),
        ['/tmp/a.txt'],
      );
    });

    test('two picked files never resolve to the same remote path', () {
      final paths = planUploadPaths(
        fileNames: ['notes.txt', 'notes.txt', 'notes.txt'],
        directory: '/tmp',
        timestamped: true,
        now: now,
      );
      expect(paths.toSet().length, 3);
      expect(paths, [
        '/tmp/1700000000000_notes.txt',
        '/tmp/1700000000000_notes-2.txt',
        '/tmp/1700000000000_notes-3.txt',
      ]);
    });

    test('uniquing keeps the extension where the name has one', () {
      final paths = planUploadPaths(
        fileNames: ['archive.tar.gz', 'archive.tar.gz'],
        directory: '/tmp',
        timestamped: false,
      );
      expect(paths.last, '/tmp/archive.tar-2.gz');
    });

    test('names that only differ by punctuation still get separate paths', () {
      final paths = planUploadPaths(
        fileNames: ['my file.txt', 'my+file.txt'],
        directory: '/tmp',
        timestamped: false,
      );
      expect(paths.toSet().length, 2);
    });
  });

  group('uploadPasteText', () {
    test('quotes a unix path so a space cannot split it', () {
      expect(
        uploadPasteText(['/tmp/my file.txt'], RemoteShellType.unix),
        r"'/tmp/my file.txt'",
      );
    });

    test('quotes for powershell on a windows session', () {
      expect(
        uploadPasteText([
          r'C:\Users\Jan Kowalski\a.txt',
        ], RemoteShellType.powershell),
        r'"C:\Users\Jan Kowalski\a.txt"',
      );
    });

    test('separates a batch with spaces so it reads as one argument list', () {
      expect(
        uploadPasteText(['/tmp/a.c', '/tmp/b.c'], RemoteShellType.unix),
        "'/tmp/a.c' '/tmp/b.c'",
      );
    });

    test('escapes a quote inside the path rather than ending the string', () {
      expect(
        uploadPasteText(["/tmp/it's.txt"], RemoteShellType.unix),
        r"'/tmp/it'\''s.txt'",
      );
    });
  });

  group('uploadPasteAction', () {
    UploadPasteAction action({
      bool terminalShown = true,
      bool autoPaste = true,
      bool waited = false,
      bool typedMeanwhile = false,
    }) => uploadPasteAction(
      terminalShown: terminalShown,
      autoPaste: autoPaste,
      waited: waited,
      typedMeanwhile: typedMeanwhile,
    );

    test('types the paths in when nothing moved under the user', () {
      expect(action(), UploadPasteAction.paste);
    });

    test('offers them when auto-paste is off', () {
      expect(action(autoPaste: false), UploadPasteAction.offer);
    });

    test('offers them when the upload waited in the queue', () {
      expect(action(waited: true), UploadPasteAction.offer);
    });

    test('offers them when something was typed meanwhile', () {
      expect(action(typedMeanwhile: true), UploadPasteAction.offer);
    });

    test('holds them for a terminal that is out of sight', () {
      expect(action(terminalShown: false), UploadPasteAction.hold);
      expect(
        action(terminalShown: false, autoPaste: false),
        UploadPasteAction.hold,
      );
    });
  });

  group('tmpDirectoryFromOutput', () {
    test('takes the answer after an error a login script printed first', () {
      const output =
          "bash: line 38: export: `A=B': not a valid identifier\n/tmp";

      expect(tmpDirectoryFromOutput(output, powershell: false), '/tmp');
    });

    test('keeps a TMPDIR the shell set', () {
      expect(
        tmpDirectoryFromOutput('/var/folders/x1/T/', powershell: false),
        '/var/folders/x1/T/',
      );
    });

    test('falls back to /tmp when the answer is not an absolute path', () {
      expect(tmpDirectoryFromOutput('', powershell: false), '/tmp');
      expect(
        tmpDirectoryFromOutput('fish: Unsupported use of', powershell: false),
        '/tmp',
      );
    });

    test('spells a Windows temp directory the way SFTP does', () {
      expect(
        tmpDirectoryFromOutput(
          'C:\\Users\\me\\AppData\\Local\\Temp\\\r\n',
          powershell: true,
        ),
        '/C:/Users/me/AppData/Local/Temp',
      );
    });

    test('falls back to /tmp when PowerShell answers with an error', () {
      expect(
        tmpDirectoryFromOutput('The term is not recognized', powershell: true),
        '/tmp',
      );
    });
  });
}
