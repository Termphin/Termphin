import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/sftp_service.dart';

import '../../support/sftp_fakes.dart';

const _regular = 1 << 15;
const _link = (1 << 15) + (1 << 13);

const _me = 1000;
const _other = 33;

/// A file on [_FakeDisk], with who may do what with it.
class _Node {
  _Node(
    this.text, {
    this.permissions = 0x1A4,
    this.owner = _me,
    this.group = _me,
  }) : target = null;

  _Node.link(this.target)
    : text = '',
      permissions = 0x1FF,
      owner = _me,
      group = _me;

  String text;
  int permissions;
  int owner;
  int group;
  final String? target;
}

/// One account's view of a server: new files are its own and `644`, and only
/// root gives files away.
class _FakeDisk implements SftpClient {
  _FakeDisk(this.nodes);

  final Map<String, _Node> nodes;
  int uid = _me;
  Set<int> groups = {_me};
  bool folderReadOnly = false;
  bool knowsSetStat = true;

  /// How much fits on the disk, null for no end of it.
  int? capacity;

  /// The permissions a file had each time something was written to it.
  final List<int> permissionsAtWrite = [];

  Never _fail(int code) => throw SftpStatusError(code, 'refused');

  _Node _node(String path) => nodes[path] ?? _fail(SftpStatusCode.noSuchFile);

  SftpFileAttrs _attrs(_Node node) => SftpFileAttrs(
    size: node.text.length,
    userID: node.owner,
    groupID: node.group,
    mode: SftpFileMode.value(
      (node.target == null ? _regular : _link) | node.permissions,
    ),
  );

  @override
  Future<SftpFileAttrs> stat(String path, {bool followLink = true}) async {
    final node = _node(path);
    final target = node.target;
    if (followLink && target != null) return stat(target);
    return _attrs(node);
  }

  @override
  Future<String> readlink(String path) async => _node(path).target!;

  @override
  Future<SftpFile> open(
    String path, {
    SftpFileOpenMode mode = SftpFileOpenMode.read,
  }) async {
    var node = nodes[path];
    if (node == null) {
      if (mode.flag & SftpFileOpenMode.create.flag == 0) {
        _fail(SftpStatusCode.noSuchFile);
      }
      if (folderReadOnly) _fail(SftpStatusCode.permissionDenied);
      node = nodes[path] = _Node('', owner: uid, group: groups.first);
    } else {
      final write = node.owner == uid
          ? 0x80
          : groups.contains(node.group)
          ? 0x10
          : 0x2;
      final reads = mode.flag & SftpFileOpenMode.read.flag != 0;
      if (uid != 0 &&
          (node.permissions & write == 0 ||
              reads && node.permissions & (write << 1) == 0)) {
        _fail(SftpStatusCode.permissionDenied);
      }
    }
    if (mode.flag & SftpFileOpenMode.truncate.flag != 0) node.text = '';
    return _FakeHandle(this, node);
  }

  @override
  Future<void> rename(String oldPath, String newPath) async {
    nodes[newPath] = _node(oldPath);
    nodes.remove(oldPath);
  }

  @override
  Future<void> remove(String filename) async => nodes.remove(filename);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHandle implements SftpFile {
  _FakeHandle(this.disk, this.node);

  final _FakeDisk disk;
  final _Node node;

  @override
  Future<SftpFileAttrs> stat() async => disk._attrs(node);

  @override
  Future<void> setStat(SftpFileAttrs attrs) async {
    if (!disk.knowsSetStat) disk._fail(SftpStatusCode.opUnsupported);
    final (uid, gid) = (attrs.userID, attrs.groupID);
    if (uid != null && gid != null) {
      final allowed =
          disk.uid == 0 || uid == node.owner && disk.groups.contains(gid);
      if (!allowed) disk._fail(SftpStatusCode.permissionDenied);
      node
        ..owner = uid
        ..group = gid;
    }
    final size = attrs.size;
    if (size != null) node.text = node.text.substring(0, size);
    final mode = attrs.mode;
    if (mode != null) node.permissions = mode.value & 0xFFF;
  }

  @override
  Future<void> writeBytes(
    Uint8List data, {
    int offset = 0,
    int chunkSize = 16 * 1024,
    int maxPendingRequests = 64,
  }) async {
    disk.permissionsAtWrite.add(node.permissions);
    final text = utf8.decode(data);
    final end = offset + text.length;
    final used = disk.nodes.values.fold(
      0,
      (sum, node) => sum + node.text.length,
    );
    final room = switch (disk.capacity) {
      final capacity? => capacity - used + node.text.length,
      null => end,
    };
    final rest = end < node.text.length ? node.text.substring(end) : '';
    if (end > room && end > node.text.length) {
      node.text = (node.text.substring(0, offset) + text).substring(0, room);
      disk._fail(SftpStatusCode.failure);
    }
    node.text = node.text.substring(0, offset) + text + rest;
  }

  @override
  Future<Uint8List> readBytes({int? length, int offset = 0}) async =>
      utf8.encode(node.text);

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Saving over a file must leave it the file it was: same permissions, same
/// owner, same link. It is replaced by a new one underneath, which starts out
/// with none of that.
void main() {
  late _FakeDisk disk;
  late SftpService service;

  Future<void> start(Map<String, _Node> nodes) async {
    disk = _FakeDisk(nodes);
    service = SftpService.test(
      FakeSftpSshClient(FakeSftpClient(FakeSftpTree({}))),
      () async => disk,
    );
    await service.init();
  }

  Future<void> save(String path) => service.writeStringToFile(path, 'new');

  Future<void> upload(String path) =>
      service.uploadStream(Stream.value(utf8.encode('new')), path);

  for (final (name, write) in [('saving', save), ('uploading', upload)]) {
    group(name, () {
      test('a script stays executable', () async {
        await start({'/srv/run.sh': _Node('old', permissions: 0x1ED)});
        await write('/srv/run.sh');
        expect(disk.nodes['/srv/run.sh']!.text, 'new');
        expect(disk.nodes['/srv/run.sh']!.permissions, 0x1ED);
        expect(disk.nodes, hasLength(1));
      });

      test('a private file is private before anything is in it', () async {
        await start({'/srv/.env': _Node('old', permissions: 0x180)});
        await write('/srv/.env');
        expect(disk.nodes['/srv/.env']!.permissions, 0x180);
        expect(disk.permissionsAtWrite, everyElement(0x180));
      });

      test('a link stays, and the file behind it is written', () async {
        await start({
          '/srv/real/site.conf': _Node('old', permissions: 0x1A0),
          '/srv/middle': _Node.link('real/site.conf'),
          '/etc/site.conf': _Node.link('/srv/middle'),
        });
        await write('/etc/site.conf');
        expect(disk.nodes['/etc/site.conf']!.target, '/srv/middle');
        expect(disk.nodes['/srv/middle']!.target, 'real/site.conf');
        expect(disk.nodes['/srv/real/site.conf']!.text, 'new');
        expect(disk.nodes['/srv/real/site.conf']!.permissions, 0x1A0);
        expect(disk.nodes, hasLength(3));
      });

      test('links in a circle fail and stay', () async {
        await start({'/a': _Node.link('/b'), '/b': _Node.link('/a')});
        await expectLater(write('/a'), throwsA(isA<Exception>()));
        expect(disk.nodes.keys, ['/a', '/b']);
      });

      test('root leaves the file to its owner', () async {
        await start({
          '/srv/index.php': _Node('old', owner: _other, group: _other),
        });
        disk
          ..uid = 0
          ..groups = {0};
        await write('/srv/index.php');
        final node = disk.nodes['/srv/index.php']!;
        expect((node.text, node.owner, node.group), ('new', _other, _other));
      });

      test('a shared group is kept', () async {
        await start({
          '/srv/a': _Node('old', group: _other, permissions: 0x1B4),
        });
        disk.groups = {_me, _other};
        await write('/srv/a');
        final node = disk.nodes['/srv/a']!;
        expect(
          (node.text, node.group, node.permissions),
          ('new', _other, 0x1B4),
        );
      });

      test('a new file is left to the server', () async {
        await start({});
        await write('/srv/new.txt');
        expect(disk.nodes['/srv/new.txt']!.text, 'new');
        expect(disk.nodes['/srv/new.txt']!.permissions, 0x1A4);
      });
    });
  }

  group('where a new file cannot take the old one\'s place', () {
    test('saving writes somebody else\'s file where it is', () async {
      await start({
        '/srv/a': _Node(
          'old',
          owner: _other,
          group: _other,
          permissions: 0x1B0,
        ),
      });
      disk.groups = {_me, _other};
      await save('/srv/a');
      final node = disk.nodes['/srv/a']!;
      expect((node.text, node.owner, node.permissions), ('new', _other, 0x1B0));
      expect(disk.nodes, hasLength(1));
    });

    test('saving works in a folder that takes no new files', () async {
      await start({'/etc/a': _Node('old')});
      disk.folderReadOnly = true;
      await save('/etc/a');
      expect(disk.nodes['/etc/a']!.text, 'new');
    });

    test('a full disk leaves the file as it was', () async {
      await start({'/etc/a': _Node('old'), '/etc/b': _Node('b')});
      disk
        ..folderReadOnly = true
        ..capacity = 6;
      await expectLater(
        service.writeStringToFile('/etc/a', 'longer than fits'),
        throwsA(isA<Exception>()),
      );
      expect(disk.nodes['/etc/a']!.text, 'old');
    });

    test('a shorter text leaves nothing of the old one behind', () async {
      await start({'/etc/a': _Node('the old text')});
      disk.folderReadOnly = true;
      await save('/etc/a');
      expect(disk.nodes['/etc/a']!.text, 'new');
      disk.knowsSetStat = false;
      await service.writeStringToFile('/etc/a', 'n');
      expect(disk.nodes['/etc/a']!.text, 'n');
    });

    test('a file that can only be written is still saved', () async {
      await start({'/etc/a': _Node('old', permissions: 0x80)});
      disk.folderReadOnly = true;
      await save('/etc/a');
      expect(disk.nodes['/etc/a']!.text, 'new');
    });

    test('saving works on a server that sets no permissions', () async {
      await start({'/srv/run.sh': _Node('old', permissions: 0x1ED)});
      disk.knowsSetStat = false;
      await save('/srv/run.sh');
      expect(disk.nodes['/srv/run.sh']!.text, 'new');
      expect(disk.nodes['/srv/run.sh']!.permissions, 0x1ED);
    });

    test('a file this account may not write is refused, not taken', () async {
      await start({'/srv/a': _Node('old', owner: _other, group: _other)});
      await expectLater(
        save('/srv/a'),
        throwsA(
          predicate((e) => '$e'.contains('sftp.errors.permissionDenied')),
        ),
      );
      expect(disk.nodes['/srv/a']!.text, 'old');
      expect(disk.nodes, hasLength(1));
    });

    test('an upload gives a lost group no more than anyone has', () async {
      await start({'/srv/a': _Node('old', group: _other, permissions: 0x1B0)});
      await upload('/srv/a');
      final node = disk.nodes['/srv/a']!;
      expect((node.text, node.group, node.permissions), ('new', _me, 0x180));
    });
  });
}
