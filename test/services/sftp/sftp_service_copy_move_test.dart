import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/services/sftp/cancel_token.dart';
import 'package:termphin/services/sftp/remote_file_commands.dart';
import 'package:termphin/services/sftp/sftp_remote_ops.dart';
import 'package:termphin/services/sftp/sftp_service.dart';
import 'package:termphin/utils/sftp_error_handler.dart';

import '../../support/sftp_fakes.dart';

const _ok = (exitCode: 0, stdout: '', stderr: '');
const _probeOk = (exitCode: 0, stdout: '$execProbeMarker\n', stderr: '');

void main() {
  late FakeSftpTree tree;
  late FakeSftpClient sftpClient;
  late FakeSftpSshClient ssh;
  late SftpService service;

  setUp(() {
    tree = FakeSftpTree({
      '/home/user': [sftpDir('app'), sftpFile('a.txt')],
      '/home/user/app': [],
    });
    sftpClient = FakeSftpClient(tree);
    ssh = FakeSftpSshClient(sftpClient);
    service = SftpService.test(ssh, () async => sftpClient);
  });

  group('a copy', () {
    test('asks once whether commands run, then runs cp', () async {
      ssh.onCommand = (c) => c.contains(execProbeMarker) ? _probeOk : _ok;

      await service.transferEntry(
        '/home/user/a.txt',
        '/home/user/b.txt',
        move: false,
      );
      await service.transferEntry(
        '/home/user/a.txt',
        '/home/user/c.txt',
        move: false,
      );

      expect(
        ssh.commands.where((c) => c.contains(execProbeMarker)),
        hasLength(1),
      );
      expect(ssh.commands.last, contains('cp -RPp'));
      expect(service.canRunCommands, isTrue);
    });

    test(
      'a server locked to SFTP is reported as such and remembered',
      () async {
        ssh.onCommand = (_) => _ok;

        await expectLater(
          service.transferEntry(
            '/home/user/a.txt',
            '/home/user/b.txt',
            move: false,
          ),
          throwsA(
            predicate(
              (Object? e) =>
                  resolveSftpError(e!, AppLocale.en.buildSync()) ==
                  AppLocale.en.buildSync().sftp.errors.noShell,
            ),
          ),
        );
        expect(service.canRunCommands, isFalse);
        expect(ssh.commands, hasLength(1), reason: 'no cp was attempted');
      },
    );

    test("what the server said reaches the user as written", () async {
      ssh.onCommand = (c) => c.contains(execProbeMarker)
          ? _probeOk
          : (
              exitCode: 1,
              stdout: '',
              stderr: "cp: cannot create 'b.txt': Permission denied\nmore\n",
            );

      Object? caught;
      try {
        await service.transferEntry(
          '/home/user/a.txt',
          '/home/user/b.txt',
          move: false,
        );
      } catch (e) {
        caught = e;
      }

      final t = AppLocale.en.buildSync();
      expect(
        resolveSftpError(caught!, t),
        t.sftp.errors.generic(
          error: "cp: cannot create 'b.txt': Permission denied",
        ),
      );
    });

    test('closes stdin, so internal-sftp exits instead of waiting', () async {
      ssh.onCommand = (c) => c.contains(execProbeMarker) ? _probeOk : _ok;

      await service.transferEntry(
        '/home/user/a.txt',
        '/home/user/b.txt',
        move: false,
      );
      await Future<void>.delayed(Duration.zero);

      expect(ssh.sessions, isNotEmpty);
      expect(ssh.sessions.every((s) => s.stdinClosed), isTrue);
    });
  });

  group('the probe', () {
    test('a dropped connection is not remembered as "no shell"', () async {
      var calls = 0;
      ssh.onCommand = (c) {
        calls++;
        if (calls == 1) throw SSHChannelOpenError(2, 'connect failed');
        return c.contains(execProbeMarker) ? _probeOk : _ok;
      };

      await expectLater(
        service.transferEntry(
          '/home/user/a.txt',
          '/home/user/b.txt',
          move: false,
        ),
        throwsA(anything),
      );
      expect(service.canRunCommands, isNull);

      await service.transferEntry(
        '/home/user/a.txt',
        '/home/user/b.txt',
        move: false,
      );
      expect(service.canRunCommands, isTrue);
      expect(
        ssh.commands.where((c) => c.contains(execProbeMarker)),
        hasLength(2),
        reason: 'asked again, not answered from the failure',
      );
    });

    test('a probe that never answers counts as no shell', () {
      fakeAsync((async) {
        ssh.onCommand = (_) => Completer<FakeCommandResult>().future;
        Object? caught;
        service
            .transferEntry('/home/user/a.txt', '/home/user/b.txt', move: false)
            .catchError((Object e) => caught = e);

        async.elapse(const Duration(seconds: 11));

        final t = AppLocale.en.buildSync();
        expect(resolveSftpError(caught!, t), t.sftp.errors.noShell);
        expect(service.canRunCommands, isFalse);
      });
    });

    test('a Windows path is asked about in PowerShell', () async {
      ssh.onCommand = (c) => _probeOk;

      await service.transferEntry(
        '/C:/Users/me/a.txt',
        '/C:/Users/me/b.txt',
        move: false,
      );

      expect(ssh.commands, hasLength(2));
      expect(ssh.commands, everyElement(startsWith('powershell ')));
    });
  });

  group('exit status', () {
    Future<Object?> copyFailing(FakeCommandResult result) async {
      ssh.onCommand = (c) => c.contains(execProbeMarker) ? _probeOk : result;
      try {
        await service.transferEntry(
          '/home/user/a.txt',
          '/home/user/b.txt',
          move: false,
        );
        return null;
      } catch (e) {
        return e;
      }
    }

    test('no status and nothing said counts as done', () async {
      expect(
        await copyFailing((exitCode: null, stdout: '', stderr: '')),
        isNull,
      );
    });

    test('no status but an error said is a failure', () async {
      final error = await copyFailing((
        exitCode: null,
        stdout: '',
        stderr: 'cp: disk full',
      ));
      expect(error.toString(), 'cp: disk full');
    });

    test('a silent failure still says it failed', () async {
      final error = await copyFailing((exitCode: 2, stdout: '', stderr: ''));
      expect(error.toString(), 'exit 2');
    });
  });

  group('a move', () {
    test('is a rename when the server can do one', () async {
      await service.transferEntry(
        '/home/user/a.txt',
        '/home/user/app/a.txt',
        move: true,
      );

      expect(ssh.commands, isEmpty);
      expect(tree.children['/home/user/app']!.map((e) => e.filename), [
        'a.txt',
      ]);
    });

    test('falls back to mv when the rename fails across filesystems', () async {
      ssh.onCommand = (c) => c.contains(execProbeMarker) ? _probeOk : _ok;
      sftpClient.renameErrors['/home/user/a.txt'] = SftpStatusError(
        SftpStatusCode.failure,
        'EXDEV',
      );

      await service.transferEntry(
        '/home/user/a.txt',
        '/mnt/disk/a.txt',
        move: true,
      );

      expect(ssh.commands.last, contains('mv --'));
    });

    test('a server without rename at all gets mv too', () async {
      ssh.onCommand = (c) => c.contains(execProbeMarker) ? _probeOk : _ok;
      sftpClient.renameErrors['/home/user/a.txt'] = SftpStatusError(
        SftpStatusCode.opUnsupported,
        'unsupported',
      );

      await service.transferEntry(
        '/home/user/a.txt',
        '/mnt/disk/a.txt',
        move: true,
      );

      expect(ssh.commands.last, contains('mv --'));
    });

    test('a failed mv says what mv said', () async {
      ssh.onCommand = (c) => c.contains(execProbeMarker)
          ? _probeOk
          : (exitCode: 1, stdout: '', stderr: 'mv: cannot move: Read-only\n');
      sftpClient.renameErrors['/home/user/a.txt'] = SftpStatusError(
        SftpStatusCode.failure,
        'EXDEV',
      );

      await expectLater(
        service.transferEntry('/home/user/a.txt', '/mnt/ro/a.txt', move: true),
        throwsA(
          isA<RemoteCommandException>().having(
            (e) => e.message,
            'message',
            'mv: cannot move: Read-only',
          ),
        ),
      );
    });

    test('a refusal the server means is not retried as mv', () async {
      sftpClient.renameErrors['/home/user/a.txt'] = SftpStatusError(
        SftpStatusCode.permissionDenied,
        'denied',
      );

      await expectLater(
        service.transferEntry('/home/user/a.txt', '/root/a.txt', move: true),
        throwsA(anything),
      );
      expect(ssh.commands, isEmpty);
    });
  });

  group('replacing', () {
    setUp(() {
      tree.children['/home/user']!.add(sftpFile('b.txt'));
      tree.contents['/home/user/a.txt'] = 'new';
      tree.contents['/home/user/b.txt'] = 'old';
    });

    List<String> names() => [
      for (final entry in tree.children['/home/user']!) entry.filename,
    ];

    /// The server, doing what `cp` is asked to.
    void runCp({FakeCommandResult? failing, String? leaves}) {
      ssh.onCommand = (c) {
        if (c.contains(execProbeMarker)) return _probeOk;
        if (!c.contains('cp -RPp')) return _ok;
        tree.children['/home/user']!.add(sftpFile('b.txt'));
        tree.contents['/home/user/b.txt'] = leaves ?? 'new';
        return failing ?? _ok;
      };
    }

    test('a copy takes the place of what was there', () async {
      runCp();

      await service.transferEntry(
        '/home/user/a.txt',
        '/home/user/b.txt',
        move: false,
        replace: true,
      );

      expect(tree.contents['/home/user/b.txt'], 'new');
      expect(names(), unorderedEquals(['app', 'a.txt', 'b.txt']));
    });

    test('a copy that fails leaves what was there', () async {
      runCp(
        failing: (exitCode: 1, stdout: '', stderr: 'cp: No space left'),
        leaves: 'ne',
      );

      await expectLater(
        service.transferEntry(
          '/home/user/a.txt',
          '/home/user/b.txt',
          move: false,
          replace: true,
        ),
        throwsA(isA<RemoteCommandException>()),
      );

      expect(tree.contents['/home/user/b.txt'], 'old');
      expect(names(), unorderedEquals(['app', 'a.txt', 'b.txt']));
    });

    test('a move that got somewhere before it failed loses neither', () async {
      sftpClient.renameErrors['/home/user/a.txt'] = SftpStatusError(
        SftpStatusCode.failure,
        'EXDEV',
      );
      ssh.onCommand = (c) {
        if (c.contains(execProbeMarker)) return _probeOk;
        if (!c.contains('mv --')) return _ok;
        tree.children['/home/user']!.add(sftpFile('b.txt'));
        tree.contents['/home/user/b.txt'] = 'moved';
        return (exitCode: 1, stdout: '', stderr: 'mv: cannot remove');
      };

      await expectLater(
        service.transferEntry(
          '/home/user/a.txt',
          '/home/user/b.txt',
          move: true,
          replace: true,
        ),
        throwsA(isA<RemoteCommandException>()),
      );

      expect(tree.contents['/home/user/b.txt'], 'moved');
      expect(tree.contents['/home/user/b (1).txt'], 'old');
    });

    test('a folder is replaced, not copied into', () async {
      tree.children['/home/user/app'] = [sftpFile('old.js')];
      ssh.onCommand = (c) {
        if (c.contains(execProbeMarker)) return _probeOk;
        if (c.contains('rm -rf')) return _ok;
        expect(tree.children.containsKey('/home/user/app'), isFalse);
        tree.children['/home/user']!.add(sftpDir('app'));
        tree.children['/home/user/app'] = [sftpFile('new.js')];
        return _ok;
      };

      await service.transferEntry(
        '/srv/app',
        '/home/user/app',
        move: false,
        replace: true,
      );

      expect(tree.children['/home/user/app']!.single.filename, 'new.js');
      expect(names(), unorderedEquals(['app', 'a.txt', 'b.txt']));
    });

    test('nothing goes over what is there without being told to', () async {
      runCp();
      for (final move in [true, false]) {
        await expectLater(
          service.transferEntry(
            '/home/user/a.txt',
            '/home/user/b.txt',
            move: move,
          ),
          throwsA(
            predicate(
              (Object? e) =>
                  resolveSftpError(e!, AppLocale.en.buildSync()) ==
                  AppLocale.en.buildSync().sftp.errors.alreadyExists,
            ),
          ),
        );
      }
      expect(tree.contents['/home/user/b.txt'], 'old');
      expect(ssh.commands, isEmpty);
    });

    test('a stopped copy takes its leftovers along', () async {
      final running = FakeRunningSession();
      ssh.onCommand = (c) => c.contains(execProbeMarker) ? _probeOk : _ok;
      ssh.onExecute = (c) {
        if (!c.contains('cp -RPp')) return null;
        tree.children['/home/user']!.add(sftpFile('b.txt'));
        tree.contents['/home/user/b.txt'] = 'half';
        return running;
      };
      final cancel = CancelToken();
      final copying = service.transferEntry(
        '/home/user/a.txt',
        '/home/user/b.txt',
        move: false,
        replace: true,
        cancel: cancel,
      );
      await pumpEventQueue();
      cancel.cancel();

      await expectLater(copying, throwsA(isA<TransferCancelled>()));
      expect(running.stopped, isTrue);
      expect(tree.contents['/home/user/b.txt'], 'old');
      expect(names(), unorderedEquals(['app', 'a.txt', 'b.txt']));
    });
  });

  group('archives', () {
    String? failing;

    setUp(() {
      failing = null;
      tree.children['/home/user']!.add(sftpFile('site.tar.gz'));
      ssh.onCommand = (command) {
        if (command.contains(execProbeMarker)) return _probeOk;
        final error = failing;
        if (error != null) return (exitCode: 2, stdout: '', stderr: error);
        final made = RegExp(
          r"\.termphin-[\d-]+\.(?:tar\.gz|zip)",
        ).firstMatch(command);
        if (made != null) {
          tree.children['/home/user']!.add(sftpFile(made[0]!));
        }
        return _ok;
      };
    });

    List<String> names() => [
      for (final entry in tree.children['/home/user']!) entry.filename,
    ];

    test('unpack into a folder that is free, also two at once', () async {
      tree.children['/home/user']!.add(sftpDir('site'));
      tree.children['/home/user/site'] = [sftpFile('mine.txt')];
      final made = await Future.wait([
        service.extractArchive('/home/user/site.tar.gz'),
        service.extractArchive('/home/user/site.tar.gz'),
      ]);

      expect(made, unorderedEquals(['site (1)', 'site (2)']));
      expect(tree.children['/home/user/site'], hasLength(1));
    });

    void holding(List<SftpName> entries) => ssh.onCommand = (command) {
      if (command.contains(execProbeMarker)) return _probeOk;
      tree.children['/home/user/site'] = [...entries];
      return _ok;
    };

    test('of one folder with the same name make one folder', () async {
      holding([sftpDir('site')]);
      tree.children['/home/user/site/site'] = [sftpFile('index.html')];
      final made = await service.extractArchive('/home/user/site.tar.gz');

      expect(made, 'site');
      expect(names(), ['app', 'a.txt', 'site.tar.gz', 'site']);
      expect(
        [for (final e in tree.children['/home/user/site']!) e.filename],
        ['index.html'],
      );
    });

    test('of a folder called otherwise, or of more, keep it', () async {
      for (final entries in [
        [sftpDir('other')],
        [sftpDir('site'), sftpFile('LICENSE')],
        [sftpFile('site')],
      ]) {
        holding(entries);
        await service.extractArchive('/home/user/site.tar.gz');
        expect(tree.children['/home/user/site'], entries);
        tree.children.remove('/home/user/site');
        tree.children['/home/user']!.removeLast();
      }
    });

    test('of a folder that may not be moved stay as unpacked', () async {
      holding([sftpDir('site')]);
      tree.children['/home/user/site/site'] = [sftpFile('index.html')];
      sftpClient.renameErrors['/home/user/site/site'] = SftpStatusError(
        SftpStatusCode.permissionDenied,
        'no',
      );
      expect(await service.extractArchive('/home/user/site.tar.gz'), 'site');
      expect(tree.children['/home/user/site/site'], hasLength(1));
    });

    test('that fail to unpack take only their own folder along', () async {
      tree.children['/home/user']!.add(sftpDir('site'));
      tree.children['/home/user/site'] = [sftpFile('mine.txt')];
      failing = 'not in gzip format';
      await expectLater(
        service.extractArchive('/home/user/site.tar.gz'),
        throwsA(isA<RemoteCommandException>()),
      );

      expect(names(), ['app', 'a.txt', 'site.tar.gz', 'site']);
      expect(tree.children['/home/user/site'], hasLength(1));
    });

    test('never go over a file, and leave none half made', () async {
      Future<String> pack() => service.createArchive(
        '/home/user',
        ['a.txt'],
        'site.tar.gz',
        format: ArchiveFormat.tarGz,
      );
      expect(await pack(), 'site (1).tar.gz');
      expect(names(), contains('site.tar.gz'));
      expect(names().where((name) => name.startsWith('.')), isEmpty);

      failing = 'No space left on device';
      final before = names();
      await expectLater(pack(), throwsA(isA<RemoteCommandException>()));
      expect(names(), before);
    });

    test('are not tried where nothing runs, and nothing is touched', () async {
      ssh.onCommand = (_) => _ok;
      await expectLater(
        service.extractArchive('/home/user/site.tar.gz'),
        throwsA(isA<Exception>()),
      );

      expect(names(), ['app', 'a.txt', 'site.tar.gz']);
    });
  });

  test('a command that was killed did not do its work', () async {
    ssh.onExecute = (command) => command.contains(execProbeMarker)
        ? FakeSshSession(_probeOk)
        : (FakeSshSession((exitCode: null, stdout: '', stderr: ''))
            ..exitSignal = SSHSessionExitSignal(
              signalName: 'KILL',
              coreDumped: false,
              errorMessage: '',
              languageTag: '',
            ));

    await expectLater(
      service.transferEntry('/home/user/a.txt', '/home/user/b', move: false),
      throwsA(
        isA<RemoteCommandException>().having(
          (error) => error.message,
          'message',
          'SIGKILL',
        ),
      ),
    );
  });

  test('a copy that says it is done but is not there keeps the old', () async {
    ssh.onCommand = (c) => c.contains(execProbeMarker) ? _probeOk : _ok;
    tree.children['/home/user/app']!.add(sftpFile('a.txt'));
    tree.contents['/home/user/app/a.txt'] = 'old';

    await expectLater(
      service.transferEntry(
        '/home/user/a.txt',
        '/home/user/app/a.txt',
        move: false,
        replace: true,
      ),
      throwsA(isA<Exception>()),
    );
    expect(tree.contents['/home/user/app/a.txt'], 'old');
  });
}
