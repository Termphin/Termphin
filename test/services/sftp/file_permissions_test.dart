import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/file_permissions.dart';

void main() {
  test('writes a mode both ways', () {
    expect(FilePermissions.octal(0x1ED), '755');
    expect(FilePermissions.symbolic(0x1ED), 'rwxr-xr-x');
    expect(FilePermissions.octal(0), '000');
    expect(FilePermissions.octal(0x81A4), '644');
    expect(FilePermissions.octal(0xFED & 0x9FF), '4755');
  });

  test('a bit is found by who and what', () {
    expect(FilePermissions.bit(0, 0), 0x100);
    expect(FilePermissions.bit(0, 2), 0x40);
    expect(FilePermissions.bit(1, 1), 0x10);
    expect(FilePermissions.bit(2, 2), 1);
  });

  test('owner and group come out of the listing line', () {
    expect(
      FilePermissions.owners(
        '-rw-r--r--    1 www-data adm          12 Jan  1 12:00 a file.txt',
      ),
      ('www-data', 'adm'),
    );
    expect(FilePermissions.owners('drwxr-xr-x+ 2 me staff 64 Jan 1 2025 dir'), (
      'me',
      'staff',
    ));
    expect(FilePermissions.owners('a.txt'), isNull);
    expect(FilePermissions.owners(''), isNull);
  });
}
