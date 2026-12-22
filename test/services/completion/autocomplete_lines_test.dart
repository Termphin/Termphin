import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/completion/command_completion.dart';
import 'package:termphin/services/completion/command_specs.dart';
import 'package:termphin/services/completion/command_usage.dart';
import 'package:termphin/services/completion/completion_position.dart';
import 'package:termphin/services/completion/live_source.dart';
import 'package:termphin/services/completion/remote_completion.dart';

/// What autocomplete offers for whole lines, with the bundled specs: the
/// quality of it, rather than the parts it is made of.
void main() {
  final specs = CommandSpecs.parse(
    File('assets/completion/commands.yaml').readAsStringSync(),
  );

  HostCompletionData host({
    CompletionEngine engine = CompletionEngine.bash,
    Set<String> variables = const {},
  }) => HostCompletionData(
    history: const [],
    commands: const {
      'cat', 'docker', 'dot', 'git', 'grep', 'groups', 'ls', 'sort', //
      'systemctl', 'man', 'htop',
    },
    engine: engine,
    variables: variables,
  );

  CompletionPosition at(
    String line, {
    CompletionEngine engine = CompletionEngine.bash,
  }) => CompletionPosition.read(line, specs: specs, engine: engine);

  List<String> labels(
    String line, {
    List<String> history = const [],
    List<Candidate> live = const [],
    List<Candidate> server = const [],
    bool onlyFiles = false,
    CompletionEngine engine = CompletionEngine.bash,
    Set<String> variables = const {},
  }) => [
    for (final s in suggest(
      line,
      host(engine: engine, variables: variables),
      ranked: rankHistory(history),
      specs: specs,
      answer: HostAnswer(live: live, server: server, onlyFiles: onlyFiles),
    ))
      s.label,
  ];

  List<LiveSource> sources(String line) => at(line).live?.sources ?? const [];

  group('answered without the host', () {
    test('subcommands in the order they are used, each with a word on it', () {
      final s = suggest('docker ', host(), specs: specs);

      expect(s.take(3).map((x) => x.label), ['ps', 'logs', 'exec']);
      expect(s.first.about, 'List containers');
      expect(at('docker ').asksHost, isFalse);
      expect(labels('git ch'), ['checkout', 'cherry-pick']);
      expect(labels('docker compose l'), ['logs']);
    });

    test('a command begins after |, && and ;, and after sudo', () {
      expect(labels('ls | gre'), ['grep']);
      expect(labels('make && doc'), ['docker']);
      expect(labels('ls | sort -').take(2), ['-n', '-r']);
      expect(labels('sudo systemctl res').first, 'restart');
      expect(labels('FOO=1 git ').first, 'status');
      expect(labels(r'docker rm $(docker p').take(1), ['ps']);
      expect(labels('ls | '), ['grep', 'sort']);
    });

    test('a well-known command goes before a shorter unknown one', () {
      expect(labels('do').first, 'docker');
    });

    test('options, by their short name or the long one typed', () {
      expect(labels('ls -').first, '-la');
      expect(labels('git commit --am'), ['--amend']);
      expect(labels('docker logs --ta'), ['--tail']);
      expect(labels('docker logs --tail '), ['50', '100', '500', 'all']);
      expect(labels('nginx -s '), ['reload', 'quit', 'stop', 'reopen']);
    });

    test('variables, by name', () {
      expect(labels(r'echo $HO', variables: {'HOSTNAME', 'HOME', 'PATH'}), [
        r'$HOME',
        r'$HOSTNAME',
      ]);
      expect(labels(r'for file in *; do cat "$fi'), [r'$file']);
      expect(
        suggest(
          r'cd ${HO',
          host(variables: {'HOME'}),
          specs: specs,
        ).single.insert,
        'ME}',
      );
    });

    test('names of commands after man and which', () {
      expect(labels('man syst'), ['systemctl']);
    });

    test('it works where the host has no completion at all', () {
      const none = CompletionEngine.none;
      expect(labels('git ch', engine: none).first, 'checkout');
      expect(at('cat ', engine: none).live?.sources, [LiveSource.file]);
      expect(at('frob x', engine: none).live?.sources, [LiveSource.file]);
      expect(at('frob ', engine: none).asksHost, isFalse);
    });
  });

  group('what the host is asked for', () {
    test('the things that go there, not its own completion', () {
      expect(sources('systemctl restart ng'), [LiveSource.unit]);
      expect(sources('journalctl -u '), [LiveSource.unit]);
      expect(sources('journalctl --unit=ng'), [LiveSource.unit]);
      expect(sources('docker logs -f '), [LiveSource.containerAny]);
      expect(sources('docker compose up -d '), [LiveSource.service]);
      expect(sources('docker-compose logs '), [LiveSource.service]);
      expect(sources('git switch '), [LiveSource.branch]);
      expect(sources('git push '), [LiveSource.remote]);
      expect(sources('git push origin '), [LiveSource.ownBranch]);
      expect(sources('npm run '), [LiveSource.npmScript]);
      expect(sources('cd '), [LiveSource.dir]);
      expect(sources('ls > '), [LiveSource.file]);
      expect(at('systemctl restart ng').server, isNull);
    });

    test('nothing where there is nothing to guess', () {
      for (final line in [
        'git commit -m ', 'echo ', 'grep ', 'for i', 'cat << E', //
        r'echo $(ls -l)', 'ls # no',
      ]) {
        expect(at(line).asksHost, isFalse, reason: line);
        expect(labels(line), isEmpty, reason: line);
      }
    });

    test('its own completion for a command nothing is known of', () {
      expect(at('ls | frob --x').server, 'frob --');
      expect(at('sudo frob a').server, 'frob ');
      expect(at('kubectl get ').server, 'kubectl get ');
    });

    test('in the directory the command will run in', () {
      expect(at('cd src && cd lib; cat ').directories, ['src', 'lib']);
      expect(at('git -C ../web switch ').directories, ['../web']);
      expect(at('cat ').key, isNot(at('cd src && cat ').key));
    });

    test('one answer serves the rest of the word', () {
      expect(at('cat src/a').key, at('cat src/ab').key);
      expect(at('cat src/a').key, isNot(at('cat lib/a').key));
      expect(at('apt install ng').live?.prefix, 'ng');
      expect(at('apt install nginx').key, at('apt install ng').key);
      expect(at('apt install n').asksHost, isFalse);
    });

    test('compose with the file it was given, podman as itself', () {
      expect(at('docker compose -f prod.yml logs ').live?.composeOptions, [
        '-f',
        'prod.yml',
      ]);
      expect(at('podman logs ').live?.tool, 'podman');
    });
  });

  group('answers from the host', () {
    const files = [
      Candidate('README.md', runnable: false),
      Candidate('.env', runnable: false),
      Candidate('src/'),
      Candidate('app.py', runnable: false),
      Candidate('run.sh'),
    ];

    test('hidden files wait for a dot', () {
      expect(labels('cat ', live: files), isNot(contains('.env')));
      expect(labels('cat .', live: files), ['.env']);
    });

    test('files the command is made for go first', () {
      expect(labels('python3 ', live: files).take(2), ['app.py', 'src/']);
    });

    test('only what can be run is offered as a command', () {
      expect(labels('RE', live: files), isEmpty);
      expect(labels('ru', live: files), ['./run.sh']);
    });

    test('a file already on the line is not offered again', () {
      expect(labels('cp app.py ', live: files), isNot(contains('app.py')));
    });

    test('files are no guess for a command nobody knows', () {
      const server = [Candidate('README.md')];
      expect(labels('frob ', server: server, onlyFiles: true), isEmpty);
      expect(labels('frob RE', server: server, onlyFiles: true), ['README.md']);
    });

    test('a value after = is typed without the option again', () {
      const units = [Candidate('nginx', about: 'Web server')];
      for (final engine in [CompletionEngine.bash, CompletionEngine.fish]) {
        final s = suggest(
          'journalctl --unit=ng',
          host(engine: engine),
          specs: specs,
          answer: const HostAnswer(live: units),
        );
        expect(s.single.insert, 'inx ', reason: '$engine');
        expect(s.single.about, 'Web server');
      }
    });

    test('a host keeps the user typed before it, a remote path its colon', () {
      final s = suggest(
        'ssh root@a',
        host(),
        specs: specs,
        answer: const HostAnswer(live: [Candidate('api')]),
      );
      expect(s.single.insert, 'pi ');

      final path = suggest(
        'scp a.txt a',
        host(),
        specs: specs,
        answer: const HostAnswer(live: [Candidate('api:')]),
      );
      expect(path.single.insert, 'pi:');
    });

    test('an image is matched past its colon', () {
      final s = suggest(
        'docker run nginx:al',
        host(),
        specs: specs,
        answer: const HostAnswer(live: [Candidate('nginx:alpine')]),
      );
      expect(s.single.insert, 'pine ');
    });
  });

  group('history', () {
    test('words rank by use in the same place', () {
      const past = ['git switch dev', 'git push', 'git push', 'git add a'];
      final s = labels('git ', history: past);

      expect(s.first, 'git add a');
      expect(s.indexOf('push'), lessThan(s.indexOf('status')));
      expect(
        labels(
          'git switch ',
          history: past,
          live: const [Candidate('main'), Candidate('dev')],
        ),
        ['git switch dev', 'dev', 'main'],
      );
    });

    test('one whole command goes first, the others after the words', () {
      final s = labels('git st', history: ['git stash', 'git status -s']);

      expect(s, ['git status -s', 'status', 'stash', 'git stash']);
    });

    test('an alias used before is offered, one mistyped once is not', () {
      expect(
        labels('git c', history: ['git co a', 'git co b']),
        contains('co'),
      );
      expect(
        labels('git c', history: ['git cmomit']),
        isNot(contains('cmomit')),
      );
    });

    test('the command being typed is found on its own', () {
      final s = suggest(
        'cd web && git pul',
        host(),
        specs: specs,
        ranked: ['git pull origin main'],
      );
      expect(s.first.label, 'git pull origin main');
      expect(s.first.insert, 'l origin main');
    });

    test('when nothing begins so, it is searched, and replaces the line', () {
      final s = suggest(
        'zq nginx',
        host(),
        specs: specs,
        ranked: ['tail -f zq/nginx.log', 'ls'],
      );
      expect(s.single.label, 'tail -f zq/nginx.log');
      expect(s.single.insert, 'tail -f zq/nginx.log');
      expect(s.single.erase, 8);
    });

    test('a command that does not exist is kept only once repeated', () {
      final data = host();
      data.remember('gti status');
      expect(data.history, isEmpty);
      data.remember('gti status');
      expect(data.history, ['gti status']);

      data
        ..remember('cd /srv')
        ..remember('sudo htop')
        ..remember('./deploy.sh');
      expect(data.history, hasLength(4));
    });

    test('secrets are not counted as words', () {
      final usage = CommandUsage(specs)
        ..add('frob token=abc')
        ..add('frob token=abc');
      expect(usage.words('frob'), isEmpty);
    });
  });
}
