import 'package:flutter_test/flutter_test.dart';

import 'package:termphin/services/sftp/remote_path.dart';
import 'package:termphin/utils/sftp_path.dart';

void main() {
  group('remotePathSegments', () {
    test('POSIX', () {
      expect(remotePathSegments('/a/b/c'), ['a', 'b', 'c']);
      expect(remotePathSegments('/'), <String>[]);
      expect(remotePathSegments('/a/b/'), ['a', 'b']);
    });

    test('Windows carries the drive letter as the first segment', () {
      expect(remotePathSegments('/C:/Users/me'), ['C:', 'Users', 'me']);
      expect(remotePathSegments('/C:/'), ['C:']);
      expect(remotePathSegments('/D:'), ['D:']);
    });
  });

  group('joinRemotePath', () {
    test('POSIX', () {
      expect(joinRemotePath('/a/b', 'c.txt'), '/a/b/c.txt');
      expect(joinRemotePath('/', 'c.txt'), '/c.txt');
    });

    test('Windows', () {
      expect(joinRemotePath('/C:/Users', 'file.txt'), '/C:/Users/file.txt');
      expect(joinRemotePath('/C:/', 'file.txt'), '/C:/file.txt');
    });
  });

  group('remoteSegmentPath', () {
    test('POSIX', () {
      expect(remoteSegmentPath('/a/b/c', 0), '/a');
      expect(remoteSegmentPath('/a/b/c', 1), '/a/b');
      expect(remoteSegmentPath('/a/b/c', 2), '/a/b/c');
    });

    test('Windows stays on the drive for the first segment', () {
      expect(remoteSegmentPath('/C:/Users/me', 0), '/C:/');
      expect(remoteSegmentPath('/C:/Users/me', 1), '/C:/Users');
      expect(remoteSegmentPath('/C:/Users/me', 2), '/C:/Users/me');
      expect(remoteSegmentPath('/D:', 0), '/D:/');
    });
  });

  group('remoteRootPath', () {
    test('POSIX', () {
      expect(remoteRootPath('/a/b/c'), '/');
      expect(remoteRootPath('/'), '/');
    });

    test('Windows stops at the drive root', () {
      expect(remoteRootPath('/C:/Users/me'), '/C:/');
      expect(remoteRootPath('/C:/'), '/C:/');
      expect(remoteRootPath('/D:'), '/D:/');
    });
  });

  group('sftpParentPath (reused by _goUp)', () {
    test('POSIX', () {
      expect(sftpParentPath('/a/b'), '/a');
      expect(sftpParentPath('/a'), '/');
      expect(sftpParentPath('/'), '/');
    });

    test('Windows stops at the drive root', () {
      expect(sftpParentPath('/C:/Users/me'), '/C:/Users');
      expect(sftpParentPath('/C:/Users'), '/C:/');
      expect(sftpParentPath('/C:/'), '/C:/');
    });
  });

  group('buildSftpQuickLocations', () {
    test('Windows lists home, detected drives and standard folders', () {
      final locations = buildSftpQuickLocations(
        homePath: '/C:/Users/mike',
        currentPath: '/C:/Users/mike',
        rootNames: ['D:', 'C:'],
      );
      expect(locations.map((l) => l.path).toList(), [
        '/C:/Users/mike',
        '/C:/',
        '/D:/',
        '/C:/Users',
        '/C:/Program Files',
        '/C:/ProgramData',
        '/C:/Windows',
      ]);
      expect(locations.first.kind, SftpQuickLocationKind.home);
      expect(locations[1].kind, SftpQuickLocationKind.drive);
      expect(locations[2].kind, SftpQuickLocationKind.drive);
    });

    test('Windows falls back to home drive when root listing is absent', () {
      final locations = buildSftpQuickLocations(homePath: '/D:/Users/mike');
      expect(locations.map((l) => l.path).toList(), [
        '/D:/Users/mike',
        '/D:/',
        '/D:/Users',
        '/D:/Program Files',
        '/D:/ProgramData',
        '/D:/Windows',
      ]);
    });

    test('Linux filters standard FHS folders by what exists in /', () {
      final locations = buildSftpQuickLocations(
        homePath: '/home/mike',
        rootNames: ['bin', 'etc', 'home', 'proc', 'tmp', 'var'],
      );
      expect(locations.map((l) => l.path).toList(), [
        '/home/mike',
        '/',
        '/home',
        '/etc',
        '/var',
        '/tmp',
      ]);
    });

    test('macOS is detected from root entries and shows macOS locations', () {
      final locations = buildSftpQuickLocations(
        homePath: '/Users/mike',
        rootNames: [
          'Applications',
          'Library',
          'System',
          'Users',
          'Volumes',
          'tmp',
        ],
      );
      expect(locations.map((l) => l.path).toList(), [
        '/Users/mike',
        '/',
        '/Applications',
        '/Users',
        '/Volumes',
        '/Library',
        '/tmp',
      ]);
    });
  });
}
