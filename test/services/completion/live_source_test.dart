import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/completion/command_specs.dart';
import 'package:termphin/services/completion/completion_position.dart';
import 'package:termphin/services/completion/live_source.dart';
import 'package:termphin/services/completion/remote_completion.dart';

void main() {
  final yaml = File('assets/completion/commands.yaml').readAsStringSync();
  final specs = CommandSpecs.parse(yaml);

  List<String> texts(LiveSource source, List<String> lines) => [
    for (final c in source.parse(lines)) c.text,
  ];

  test('units: no .service, no templates, the system\'s own last', () {
    expect(
      texts(LiveSource.unit, [
        'systemd-udevd.service\tDevices',
        'nginx.service\tWeb server',
        'getty@.service',
        'backup.timer',
        'nginx.service',
      ]),
      ['nginx', 'backup.timer', 'systemd-udevd'],
    );
  });

  test('branches: the one checked out goes last, or first to push it', () {
    const lines = ['*main\tnow', ' dev\t2 days ago', ' main\tnow'];
    expect(texts(LiveSource.branch, lines), ['dev', 'main']);
    expect(texts(LiveSource.ownBranch, lines), ['main', 'dev']);
  });

  test('scripts say what they run; a broken package.json says nothing', () {
    expect(LiveSource.npmScript.parse(['{"scripts":', '{"dev":"vite"}}']), [
      const Candidate('dev', about: 'vite'),
    ]);
    expect(LiveSource.npmScript.parse(['{oops']), isEmpty);
    expect(LiveSource.npmScript.parse([]), isEmpty);
  });

  test('targets with their help, patterns left out', () {
    expect(
      LiveSource.target.parse(['a b: c ## Do both', '%.o: x', r'$(X): y']),
      [
        const Candidate('a', about: 'Do both'),
        const Candidate('b', about: 'Do both'),
      ],
    );
  });

  test('hosts from the config and known_hosts, no patterns', () {
    expect(
      texts(LiveSource.hostName, [
        'Host api db-*',
        '  host  web',
        '[box.lan]:2222',
        'git.example.org,10.0.0.1',
      ]),
      ['api', 'web', 'box.lan', 'git.example.org'],
    );
  });

  test('files keep their directory, and say what can be run', () {
    final files = LiveSource.file.parse([
      'lib/',
      'run*',
      'a.txt',
    ], part: 'src/');
    expect(
      [for (final f in files) f.text],
      ['src/lib/', 'src/run', 'src/a.txt'],
    );
    expect([for (final f in files) f.runnable], [true, true, false]);
    expect(texts(LiveSource.dir, ['lib/', 'run*']), ['lib/']);
  });

  test('every command in the specs says what it is', () {
    for (final name in ['git', 'docker', 'systemctl', 'ls', 'podman']) {
      expect(specs.about(name), isNotEmpty, reason: name);
    }
    expect(yaml, isNot(contains('—')));
  });

  /// The scripts run by the `sh` on this machine, in a throwaway home.
  group('on a real shell', () {
    late Directory home;
    late Directory work;

    setUp(() {
      home = Directory(
        Directory.systemTemp
            .createTempSync('termphin_live_')
            .resolveSymbolicLinksSync(),
      );
      work = Directory('${home.path}/work/it\'s \$(x)')
        ..createSync(recursive: true);
      Directory('${work.path}/web/src').createSync(recursive: true);
      File('${work.path}/web/src/a b.txt').createSync();
      File(
        '${work.path}/package.json',
      ).writeAsStringSync('{"scripts": {"dev": "vite --host"}}');
      File('${work.path}/Makefile').writeAsStringSync(
        'X := 1\n.PHONY: all\nall: build ## Everything\nbuild:\n\ttrue\n',
      );
      File('${home.path}/cwd').writeAsStringSync(work.path);
    });

    tearDown(() => home.deleteSync(recursive: true));

    Future<List<String>> ask(String line) async {
      final position = CompletionPosition.read(line, specs: specs);
      final result = await Process.run(
        'sh',
        [
          '-c',
          completeCommand(
            CompletionEngine.bash,
            position.server,
            live: position.live,
            directories: position.directories,
            cwdFile: 'cwd',
          ),
        ],
        environment: {'HOME': home.path},
        stdoutEncoding: null,
      );
      final output = Uint8List.fromList(result.stdout as List<int>);
      expect(completionDirectory(output), work.path);
      return [
        for (final c in parseAnswer(
          output,
          part: position.live?.part ?? '',
        ).live)
          c.text,
      ];
    }

    test('files, also under ~ and after an earlier cd', () async {
      expect(await ask('cat web/src/'), ['web/src/a b.txt']);
      expect(await ask('cd web && cat src/'), ['src/a b.txt']);
      expect(await ask('cat ~/'), unorderedEquals(['~/work/', '~/cwd']));
      expect(await ask('cd '), ['web/']);
      expect(await ask('cd nowhere && ls '), isEmpty);
    });

    test('a package\'s scripts, from a directory inside it too', () async {
      expect(await ask('npm run '), ['dev']);
      expect(await ask('cd web/src && npm run '), ['dev']);
    });

    test('a makefile\'s targets', () async {
      expect(await ask('make '), ['all', 'build']);
    });

    test('what is typed is never run', () async {
      final trap = File('${home.path}/trap');
      await ask("cat \$(touch '${trap.path}')/");
      await ask("cat ';touch ${trap.path};'/");
      await ask("docker compose -f \"';touch ${trap.path};'\" logs ");
      await ask(
        "cd \"';touch ${trap.path};'\" && ls ",
      ).catchError((_) => <String>[]);
      expect(trap.existsSync(), isFalse);
    });
  }, skip: Platform.isWindows);
}
