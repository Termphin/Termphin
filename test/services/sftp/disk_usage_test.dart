import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/disk_usage.dart';

void main() {
  const head = 'Filesystem 1024-blocks Used Available Capacity Mounted on\n';

  test('reads the disk out of df', () {
    final disk = parseDf(
      '$head/dev/mapper/pve-root  98497780  60000000  33448232  65% /\n',
    )!;
    expect(disk.mount, '/');
    expect(disk.total, 98497780 * 1024);
    expect(disk.free, 33448232 * 1024);
    expect(disk.share, closeTo(0.64, 0.01));
    expect(
      parseDf('${head}tank 9 1 8 12% /mnt/my media\n')!.mount,
      '/mnt/my media',
    );
    expect(parseDf(head), isNull);
  });

  test('a disk over its limit has nothing free', () {
    final disk = parseDf('$head/dev/sda1 1000 1010 -10 101% /')!;
    expect(disk.free, 0);
    expect(disk.share, 1);
  });

  test('reads a drive of Windows', () {
    final disk = parseWindowsDisk('/C:/Users/me', '1000 250\r\n')!;
    expect(disk.mount, '/C:/');
    expect(disk.used, 750);
    expect(parseWindowsDisk('/C:', ''), isNull);
  });
}
