import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/remote_shell.dart';
import 'package:termphin/services/terminal/change_directory.dart';

void main() {
  test('goes to a folder, dropping what was typed first', () {
    expect(
      changeDirectoryInput('/srv/app', RemoteShellType.unix),
      "\u0015cd '/srv/app'\r",
    );
  });

  test('a name cannot end the quotes around it', () {
    expect(
      changeDirectoryInput("/srv/it's; rm -rf ~", RemoteShellType.unix),
      "\u0015cd '/srv/it'\\''s; rm -rf ~'\r",
    );
  });

  test('a name with control characters is not typed at all', () {
    for (final name in ['/a\nid', '/a\rid', '/a\u0003id', '/a\u001B[0m']) {
      expect(changeDirectoryInput(name, RemoteShellType.unix), isNull);
      expect(changeDirectoryInput(name, RemoteShellType.powershell), isNull);
    }
  });

  test('Windows gets its own command and its own path', () {
    expect(
      changeDirectoryInput(r"/C:/Users/me/it's", RemoteShellType.powershell),
      r"Set-Location -LiteralPath 'C:\Users\me\it''s'"
      '\r',
    );
  });
}
