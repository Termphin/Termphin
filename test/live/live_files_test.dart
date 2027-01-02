@Tags(['live'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/services/sftp/cancel_token.dart';
import 'package:termphin/services/sftp/copy_between.dart';
import 'package:termphin/services/sftp/remote_file_commands.dart';
import 'package:termphin/services/sftp/sftp_remote_ops.dart';
import 'package:termphin/services/sftp/sftp_service.dart';
import 'package:termphin/services/ssh/remote_agent_service.dart';
import 'package:termphin/services/ssh/ssh_service.dart';
import 'package:termphin/utils/sftp_path.dart';

import 'live_env.dart';

/// What the file browser has servers do, against real ones: a different `sh`,
/// `find`, `tar` and `sudo` on each.
///
/// `TERMPHIN_LIVE_FILES` lists them as `port:user:password`, with commas
/// between. One whose account has sudo says so with `:sudo` at the end.
final _targets = [
  for (final entry in (Platform.environment['TERMPHIN_LIVE_FILES'] ?? '').split(
    ',',
  ))
    if (entry.split(':') case [
      final port,
      final user,
      final password,
      ...final more,
    ])
      (
        port: int.parse(port),
        user: user,
        password: password,
        sudo: more.contains('sudo'),
      ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (_targets.isEmpty) {
    test('files', () {}, skip: 'TERMPHIN_LIVE_FILES is not set');
    return;
  }
  setUpAll(initLiveEnv);

  for (final target in _targets) {
    group('${target.user}@${target.port}', () {
      late SshService ssh;
      late SftpService sftp;
      late String home;
      late String scratch;
      late bool windows;

      setUpAll(() async {
        ssh = SshService();
        await ssh.connect(
          SshProfile(
            id: 'live',
            name: 'live',
            host: '127.0.0.1',
            port: target.port,
            username: target.user,
            authMethod: AuthMethod.password,
            password: target.password,
            createdAt: DateTime.now(),
          ),
          onHostKeyPrompt: acceptHostKey,
        );
        sftp = SftpService(ssh.client!);
        await sftp.init();
        home = await sftp.sftp.absolute('.');
        windows = isWindowsSftpPath(home);
        expect(await sftp.commandsRun(home), isTrue);
      });

      setUp(() async {
        scratch =
            "$home/it's a \$HOME & test ${DateTime.now().microsecondsSinceEpoch}";
        await sftp.createDirectory(scratch);
      });

      tearDown(() async {
        try {
          await sftp.deleteTree(scratch, isDirectory: true);
        } catch (_) {}
      });

      tearDownAll(() => ssh.disconnect());

      Future<void> write(String path, String content) =>
          sftp.uploadStream(Stream.value(utf8.encode(content)), path);

      Future<List<String>> names(String folder) async => [
        for (final entry in await sftp.listDirectory(folder))
          if (entry.filename != '.' && entry.filename != '..') entry.filename,
      ]..sort();

      Future<void> tree(String root) async {
        await sftp.createDirectory(root);
        await sftp.createDirectory('$root/sub dir');
        await sftp.createDirectory('$root/.hidden');
        await write('$root/one.txt', 'one');
        await write('$root/sub dir/Zażółć.TXT', 'two');
        await write('$root/.hidden/three.txt', 'three');
      }

      test('copies, replaces and moves', () async {
        await write('$scratch/a.txt', 'new');
        await write('$scratch/b.txt', 'old');
        await sftp.transferEntry(
          '$scratch/a.txt',
          '$scratch/b.txt',
          move: false,
          replace: true,
        );
        expect(await sftp.readFileString('$scratch/b.txt'), 'new');
        expect(await names(scratch), ['a.txt', 'b.txt']);

        await tree('$scratch/from');
        await tree('$scratch/to');
        await write('$scratch/to/gone.txt', 'x');
        await sftp.transferEntry(
          '$scratch/from',
          '$scratch/to',
          move: false,
          replace: true,
        );
        expect(await names('$scratch/to'), ['.hidden', 'one.txt', 'sub dir']);

        await sftp.transferEntry(
          '$scratch/from',
          '$scratch/to',
          move: true,
          replace: true,
        );
        expect(await names(scratch), ['a.txt', 'b.txt', 'to']);
      });

      test('a copy that fails puts back what was there', () async {
        await write('$scratch/b.txt', 'old');
        await expectLater(
          sftp.transferEntry(
            '$scratch/never-there',
            '$scratch/b.txt',
            move: false,
            replace: true,
          ),
          throwsA(anything),
        );
        expect(await sftp.readFileString('$scratch/b.txt'), 'old');
        expect(await names(scratch), ['b.txt']);
      });

      test('deletes a tree at once, and not through a link', () async {
        await tree('$scratch/outside');
        await tree('$scratch/doomed');
        for (var i = 0; i < 40; i++) {
          await sftp.createEmptyFile('$scratch/doomed/$i');
        }
        if (!windows) {
          await sftp.sftp.link('$scratch/outside', '$scratch/doomed/link');
        }
        await sftp.deleteTree('$scratch/doomed', isDirectory: true);
        expect(await names(scratch), ['outside']);
        expect(await names('$scratch/outside'), hasLength(3));
      });

      test('finds by name', () async {
        await tree('$scratch/t');
        Future<List<String>> find(String query, {bool hidden = false}) async {
          final found = await sftp.search(scratch, query, showHidden: hidden);
          return [for (final entry in found.entries) entry.filename]..sort();
        }

        expect(await find('txt'), ['t/one.txt', 't/sub dir/Zażółć.TXT']);
        expect(await find('txt', hidden: true), hasLength(3));
        expect(await find('sub D'), ['t/sub dir']);
        expect(await find('*'), isEmpty);
        expect(await find('[o]'), isEmpty);
        final few = await sftp.search(scratch, 't', showHidden: true, limit: 2);
        expect(few.entries, hasLength(2));
        expect(few.more, isTrue);
      });

      for (final format in ArchiveFormat.values) {
        test('packs and unpacks ${format.extension}', () async {
          await tree('$scratch/-t');
          await write('$scratch/plain.txt', 'plain');
          final String made;
          try {
            made = await sftp.createArchive(
              scratch,
              ['-t', 'plain.txt'],
              'all${format.extension}',
              format: format,
            );
          } on RemoteCommandException catch (error) {
            expect(error.message, 'zip is not installed on this server');
            return;
          }
          expect(made, 'all${format.extension}');
          final out = await Future.wait([
            for (var i = 0; i < 2; i++) sftp.extractArchive('$scratch/$made'),
          ]);
          expect(out, unorderedEquals(['all', 'all (1)']));
          for (final folder in out) {
            expect(await names('$scratch/$folder'), ['-t', 'plain.txt']);
            expect(
              await sftp.readFileString(
                '$scratch/$folder/-t/sub dir/Zażółć.TXT',
              ),
              'two',
            );
            expect(
              await sftp.readFileString(
                '$scratch/$folder/-t/.hidden/three.txt',
              ),
              'three',
            );
          }
          final again = await sftp.createArchive(
            scratch,
            ['plain.txt'],
            made,
            format: format,
          );
          expect(again, 'all (1)${format.extension}');
          expect(
            (await sftp.listDirectory(
              scratch,
            )).where((entry) => entry.filename.startsWith('.termphin')),
            isEmpty,
          );
        });
      }

      test('a broken archive leaves nothing behind', () async {
        for (final extension in ['.zip', '.tar.gz']) {
          await write('$scratch/broken$extension', 'not an archive at all');
          await expectLater(
            sftp.extractArchive('$scratch/broken$extension'),
            throwsA(isA<RemoteCommandException>()),
          );
          expect(await sftp.exists('$scratch/broken'), isFalse);
        }
      });

      test('a name is never read as a command', () async {
        final odd = windows
            ? ["it's", "x’; New-Item 'hacked'; ’", 'a \$(Get-Date) `b']
            : [
                "it's",
                "a\\'; touch hacked; #",
                "b\\\\'; touch hacked; '",
                'c "\$(touch hacked)" `touch hacked`',
                'd\\',
                '-rf',
              ];
        for (final name in odd) {
          final folder = '$scratch/$name';
          await sftp.createDirectory(folder);
          await write('$folder/in.txt', 'in');
          await sftp.transferEntry(folder, '$scratch/copy', move: false);
          expect(await sftp.readFileString('$scratch/copy/in.txt'), 'in');
          await sftp.deleteTree('$scratch/copy', isDirectory: true);
          expect(await sftp.folderSize(folder), greaterThan(0));
          final found = await sftp.search(folder, 'in', showHidden: true);
          expect([for (final e in found.entries) e.filename], ['in.txt']);
          final packed = await sftp.createArchive(
            scratch,
            [name],
            '$name.tar.gz',
            format: ArchiveFormat.tarGz,
          );
          final out = await sftp.extractArchive('$scratch/$packed');
          expect(out, '$name (1)');
          expect(await names('$scratch/$out'), [
            'in.txt',
          ], reason: 'one folder, not one inside another');
          await sftp.deleteTree('$scratch/$out', isDirectory: true);
          await sftp.deletePath('$scratch/$packed');
          await sftp.deleteTree(folder, isDirectory: true);
          expect(await names(scratch), isEmpty, reason: name);
        }
        expect(await sftp.exists('$home/hacked'), isFalse);
      });

      test('a search that is stopped ends on the server too', () async {
        if (windows) return;
        final cancel = CancelToken();
        final searching = sftp.search(
          '/',
          'nothing is called this',
          showHidden: true,
          cancel: cancel,
        );
        await Future<void>.delayed(const Duration(milliseconds: 40));
        cancel.cancel();
        await expectLater(searching, throwsA(isA<TransferCancelled>()));
        await Future<void>.delayed(const Duration(milliseconds: 500));
        final running = utf8.decode(
          await ssh.client!.run(
            'ps -ef 2>/dev/null | grep "nothing is called" | grep -v grep; true',
          ),
        );
        expect(running.trim(), isEmpty);
      });

      test('work started at once shares one channel', () async {
        final own = SftpService(ssh.client!);
        await Future.wait([for (var i = 0; i < 30; i++) own.exists(home)]);
        final others = [for (var i = 0; i < 6; i++) SftpService(ssh.client!)];
        await Future.wait([for (final other in others) other.stat(home)]);
        await Future.wait([
          for (final s in [own, ...others]) s.close(),
        ]);
      });

      test('a folder says how big it is', () async {
        await write('$scratch/big.bin', 'x' * 300000);
        final size = await sftp.folderSize(scratch);
        expect(size, inInclusiveRange(290000, 400000));
      });

      test('a folder knows the disk it is on', () async {
        final disk = (await sftp.diskOf(scratch))!;
        expect(disk.total, greaterThan(1 << 30));
        expect(disk.used + disk.free, lessThanOrEqualTo(disk.total));
        expect(isSameOrInside(scratch, disk.mount), isTrue);
      });

      test('permissions of a file and of a tree', () async {
        await tree('$scratch/t');
        await sftp.setPermissions('$scratch/t/one.txt', 0x1C0);
        Future<int> modeOf(String path) async =>
            (await sftp.stat(path)).mode!.value & 0x1FF;
        expect(await modeOf('$scratch/t/one.txt'), 0x1C0);

        await sftp.setPermissions('$scratch/t/one.txt', 0x1A4);
        await sftp.setPermissions('$scratch/t', 0x1ED, recursive: true);
        expect(await modeOf('$scratch/t'), 0x1ED);
        expect(await modeOf('$scratch/t/sub dir'), 0x1ED);
        expect(await modeOf('$scratch/t/one.txt'), 0x1A4);
      }, skip: target.port == 2230 ? 'Windows has no such permissions' : false);

      test('permissions come along to another server', () async {
        await tree('$scratch/t');
        await sftp.setPermissions('$scratch/t/one.txt', 0x180);
        await sftp.setPermissions('$scratch/t/sub dir/Zażółć.TXT', 0x1ED);
        await ssh.client!.run('ln -s one.txt ${shellQuote('$scratch/t/link')}');
        await sftp.setPermissions('$scratch/t/sub dir', 0x16D);
        await copyBetween(
          source: sftp,
          target: sftp,
          entries: [(from: '$scratch/t', to: '$scratch/u', isFolder: true)],
          label: 't',
          landed: {},
          closed: {},
          cancel: CancelToken(),
          onProgress: (_) {},
        );
        Future<int> modeOf(String path) async =>
            (await sftp.stat(path)).mode!.value & 0x1FF;
        expect(await modeOf('$scratch/u/one.txt'), 0x180);
        expect(await modeOf('$scratch/u/link'), 0x180);
        expect(await modeOf('$scratch/u/sub dir/Zażółć.TXT'), 0x1ED);
        expect(await modeOf('$scratch/u/sub dir'), 0x16D);
        for (final folder in ['t', 'u']) {
          await sftp.setPermissions('$scratch/$folder/sub dir', 0x1ED);
        }
      }, skip: target.port == 2230 ? 'Windows has no such permissions' : false);

      test('a copy can be stopped', () async {
        if (windows) return;
        final cancel = CancelToken();
        await ssh.client!.run(
          "dd if=/dev/zero of='$home/slow.bin' bs=1048576 count=400",
        );
        try {
          final copying = sftp.transferEntry(
            '$home/slow.bin',
            '$scratch/copy.bin',
            move: false,
            cancel: cancel,
          );
          await Future<void>.delayed(const Duration(milliseconds: 60));
          cancel.cancel();
          await expectLater(copying, throwsA(isA<TransferCancelled>()));
          expect(await names(scratch), isEmpty);
          final running = utf8.decode(
            await ssh.client!.run('ps | grep slow.bin | grep -v grep; true'),
          );
          expect(running, isNot(contains('cp -RPp')));
        } finally {
          await sftp.deletePath('$home/slow.bin');
        }
      });

      test('a finished command leaves nothing running', () async {
        if (windows) return;
        await write('$scratch/a', 'a');
        await sftp.transferEntry('$scratch/a', '$scratch/b', move: false);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        final running = utf8.decode(
          await ssh.client!.run(
            'ps -ef 2>/dev/null | grep "exec 3<" | grep -v grep; true',
          ),
        );
        expect(running.trim(), isEmpty);
      });

      test('reads and writes as root', () async {
        if (!target.sudo) return;
        final path = '/root/termphin it\'s ${target.port}.conf';
        await ssh.client!.run(
          "echo '${target.password}' | sudo -S sh -c "
          "'printf secret > \"/root/termphin it'\"'\"'s ${target.port}.conf\"'",
        );
        Object? refusal;
        try {
          await sftp.readAsRoot(path);
        } on RootRefused catch (error) {
          refusal = error.reason;
        }
        if (refusal != null) {
          expect(refusal, RootRefusal.needsPassword);
          await expectLater(
            sftp.readAsRoot(path, password: 'wrong'),
            throwsA(
              isA<RootRefused>().having(
                (e) => e.reason,
                'reason',
                RootRefusal.wrongPassword,
              ),
            ),
          );
        }
        final read = await sftp.readAsRoot(path, password: target.password);
        expect(utf8.decode(read), 'secret');

        await sftp.writeAsRoot(
          path,
          'changed\nżółw\n',
          password: target.password,
          size: 6,
        );
        final after = await sftp.readAsRoot(path, password: target.password);
        expect(utf8.decode(after), 'changed\nżółw\n');

        await expectLater(
          sftp.writeAsRoot(path, 'x', password: target.password, size: 6),
          throwsA(isA<RemoteCommandException>()),
        );
        expect(
          (await names(
            home,
          )).where((name) => name.startsWith('.termphin-save')),
          isEmpty,
        );
        await ssh.client!.run(
          "echo '${target.password}' | sudo -S rm -f /root/termphin*",
        );
      });

      test(
        'a save as root that runs out of room puts the old text back',
        () async {
          if (!target.sudo) return;
          const path = '/dev/shm/termphin.conf';
          Future<void> asRoot(String command) => ssh.client!.run(
            "echo '${target.password}' | sudo -S sh -c '$command'",
          );
          await asRoot(
            'yes old | head -c 3000000 > $path; chmod 600 $path; '
            'head -c 200000000 /dev/zero > /dev/shm/termphin-fill; true',
          );
          try {
            await expectLater(
              sftp.writeAsRoot(
                path,
                'new\n' * 1500000,
                password: target.password,
                size: 3000000,
              ),
              throwsA(isA<RemoteCommandException>()),
            );
            final after = await sftp.readAsRoot(
              path,
              password: target.password,
            );
            expect(after, hasLength(3000000));
            expect(utf8.decode(after.sublist(0, 8)), 'old\nold\n');
          } finally {
            await asRoot('rm -f /dev/shm/termphin*');
          }
        },
      );
    });
  }
}
