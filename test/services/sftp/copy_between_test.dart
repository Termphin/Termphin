import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/cancel_token.dart';
import 'package:termphin/services/sftp/copy_between.dart';
import 'package:termphin/services/sftp/download_service.dart';
import 'package:termphin/services/sftp/sftp_service.dart';

import '../../support/sftp_fakes.dart';

void main() {
  late FakeSftpTree from;
  late FakeSftpTree to;
  late FakeSftpClient source;
  late FakeSftpClient target;
  final progress = <TransferProgress>[];

  setUp(() {
    progress.clear();
    from = FakeSftpTree(
      {
        '/home/user': [sftpDir('site'), sftpFile('a.txt')],
        '/home/user/site': [
          sftpFile('index.html', size: 5),
          sftpDir('css'),
          sftpDir('empty'),
        ],
        '/home/user/site/css': [sftpFile('main.css', size: 3)],
        '/home/user/site/empty': [],
      },
      contents: {
        '/home/user/a.txt': 'text',
        '/home/user/site/index.html': 'hello',
        '/home/user/site/css/main.css': 'a{}',
      },
    );
    to = FakeSftpTree({'/srv': []});
    source = FakeSftpClient(from);
    target = FakeSftpClient(to);
  });

  Future<void> copy(
    List<CrossCopy> entries, {
    Set<String>? landed,
    Map<String, int>? closed,
    CancelToken? cancel,
  }) => copyBetween(
    source: SftpService(FakeSftpSshClient(source)),
    target: SftpService(FakeSftpSshClient(target)),
    entries: entries,
    label: 'site',
    landed: landed ?? {},
    closed: closed ?? {},
    cancel: cancel ?? CancelToken(),
    onProgress: progress.add,
  );

  test('takes a folder over whole, the empty ones too', () async {
    await copy([
      (from: '/home/user/site', to: '/srv/site', isFolder: true),
      (from: '/home/user/a.txt', to: '/srv/b.txt', isFolder: false),
    ]);

    expect(to.contents, {
      '/srv/site/index.html': 'hello',
      '/srv/site/css/main.css': 'a{}',
      '/srv/b.txt': 'text',
    });
    expect(to.children.keys, contains('/srv/site/empty'));
    expect(progress.last.bytes, 12);
    expect(progress.last.totalBytes, 12);
    expect(progress.last.itemCount, 3);
  });

  test('puts files into a folder that is already there', () async {
    to.children['/srv']!.add(sftpDir('site'));
    to.children['/srv/site'] = [sftpFile('own.txt')];
    to.contents['/srv/site/own.txt'] = 'mine';
    await copy([(from: '/home/user/site', to: '/srv/site', isFolder: true)]);

    expect(to.contents['/srv/site/own.txt'], 'mine');
    expect(to.contents['/srv/site/index.html'], 'hello');
  });

  test('another try leaves alone what has landed', () async {
    final landed = {'/srv/site/index.html'};
    await copy([
      (from: '/home/user/site', to: '/srv/site', isFolder: true),
    ], landed: landed);

    expect(to.contents.keys, ['/srv/site/css/main.css']);
    expect(landed, {'/srv/site/index.html', '/srv/site/css/main.css'});
    expect(progress.last.bytes, 8, reason: 'it still counts as done');
  });

  test('stops when told to', () async {
    final cancel = CancelToken()..cancel();
    await expectLater(
      copy([
        (from: '/home/user/site', to: '/srv/site', isFolder: true),
      ], cancel: cancel),
      throwsA(isA<TransferCancelled>()),
    );

    expect(to.contents, isEmpty);
  });

  group('permissions', () {
    setUp(() {
      from.children['/home/user'] = [
        sftpDir('site', permissions: 493),
        sftpFile('deploy.sh', permissions: 493),
        sftpFile('.env', permissions: 384),
      ];
      from.children['/home/user/site'] = [sftpDir('sealed', permissions: 365)];
      from.children['/home/user/site/sealed'] = [
        sftpFile('in.txt', permissions: 292),
      ];
    });

    int? of(String folder, String name) => permissionsOf(
      to.children[folder]!.singleWhere((e) => e.filename == name).attr,
    );

    test('come along with what is new', () async {
      await copy([
        for (final name in ['deploy.sh', '.env'])
          (from: '/home/user/$name', to: '/srv/$name', isFolder: false),
        (from: '/home/user/site', to: '/srv/site', isFolder: true),
      ]);

      expect(of('/srv', 'deploy.sh'), 493);
      expect(of('/srv', '.env'), 384, reason: 'a secret stays one');
      expect(of('/srv/site/sealed', 'in.txt'), 292);
      expect(target.permissionsSet, [
        ('/srv/site', 493),
        ('/srv/site/sealed', 493),
        ('/srv/site/sealed', 365),
      ], reason: 'a folder is closed once everything is in it');
    });

    test('of a closed folder come back after a copy that fails', () async {
      final site = [(from: '/home/user/site', to: '/srv/site', isFolder: true)];
      final closed = <String, int>{};
      final cancel = CancelToken();
      target.onOpen = (path) {
        if (path.contains('in.txt')) cancel.cancel();
      };
      await expectLater(
        copy(site, closed: closed, cancel: cancel),
        throwsA(isA<TransferCancelled>()),
      );
      expect(target.permissionsSet.last, ('/srv/site/sealed', 365));

      target.onOpen = null;
      target.permissionsSet.clear();
      await copy(site, closed: closed);
      expect(target.permissionsSet, [
        ('/srv/site/sealed', 493),
        ('/srv/site/sealed', 365),
      ], reason: 'open again only while the files go in');
      expect(to.contents.keys, contains('/srv/site/sealed/in.txt'));
    });

    test('of what is replaced stay', () async {
      to.children['/srv']!.add(sftpFile('deploy.sh', permissions: 448));
      await copy([
        (from: '/home/user/deploy.sh', to: '/srv/deploy.sh', isFolder: false),
      ]);

      expect(of('/srv', 'deploy.sh'), 448);
    });

    test('mean nothing on Windows, so none are given', () async {
      to.children['/C:/srv'] = [];
      await copy([
        (from: '/home/user/.env', to: '/C:/srv/.env', isFolder: false),
        (from: '/home/user/site', to: '/C:/srv/site', isFolder: true),
      ]);

      expect(of('/C:/srv', '.env'), 0);
      expect(target.permissionsSet, isEmpty);
    });
  });

  test('a name cannot leave the chosen folder of a Windows server', () async {
    from.children['/home/user/site'] = [
      sftpFile(r'..\..\x.bat', size: 1),
      sftpFile('Read.me', size: 1),
      sftpFile('read.me', size: 1),
      sftpDir('a:b'),
    ];
    from.children['/home/user/site/a:b'] = [sftpFile('in.txt', size: 1)];
    from.contents.addAll({
      r'/home/user/site/..\..\x.bat': '1',
      '/home/user/site/Read.me': '2',
      '/home/user/site/read.me': '3',
      '/home/user/site/a:b/in.txt': '4',
    });
    to.children['/C:/srv'] = [];
    await copy([(from: '/home/user/site', to: '/C:/srv/site', isFolder: true)]);

    expect(to.contents, {
      '/C:/srv/site/.._.._x.bat': '1',
      '/C:/srv/site/Read.me': '2',
      '/C:/srv/site/read (1).me': '3',
      '/C:/srv/site/a_b/in.txt': '4',
    });
  });

  test('a name goes to another Linux server as it is', () async {
    from.children['/home/user/site'] = [sftpFile(r'a\b:c', size: 1)];
    from.contents[r'/home/user/site/a\b:c'] = '1';
    await copy([(from: '/home/user/site', to: '/srv/site', isFolder: true)]);

    expect(to.contents, {r'/srv/site/a\b:c': '1'});
  });

  test('what is not text arrives byte for byte', () async {
    from.rawContents['/home/user/a.txt'] = utf8.encode('zażółć');
    await copy([(from: '/home/user/a.txt', to: '/srv/a.txt', isFolder: false)]);

    expect(to.contents['/srv/a.txt'], 'zażółć');
  });
}
