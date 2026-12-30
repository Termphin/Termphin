import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/ssh/ssh_config_import.dart';

import '../../support/certificates.dart';

void main() {
  group('parseSshConfig', () {
    test('reads each host with its name, user, port and key', () {
      final hosts = parseSshConfig('''
# work
Host web
  HostName 10.0.0.4
  User root
  Port 2222
  IdentityFile ~/.ssh/work

Host pi
  HostName=raspberry.lan
''');

      expect(hosts.map((h) => h.alias), ['web', 'pi']);
      expect(hosts[0].hostName, '10.0.0.4');
      expect(hosts[0].user, 'root');
      expect(hosts[0].port, 2222);
      expect(hosts[0].identityFile, '~/.ssh/work');
      expect(hosts[1].hostName, 'raspberry.lan');
      expect(hosts[1].user, isNull);
      expect(hosts[1].port, 22);
    });

    test('a pattern is not a machine, and lends its values to the rest', () {
      final hosts = parseSshConfig('''
Host db
  User postgres

Host *.lan !old.lan
  Port 2200

Host nas.lan old.lan

Host *
  User me
  IdentityFile ~/.ssh/id_ed25519
''');

      expect(hosts.map((h) => h.alias), ['db', 'nas.lan', 'old.lan']);
      expect(hosts[0].user, 'postgres');
      expect(hosts[0].identityFile, '~/.ssh/id_ed25519');
      expect(hosts[1].port, 2200);
      expect(hosts[1].user, 'me');
      expect(hosts[2].port, 22);
    });

    test('a host with no HostName is its own address', () {
      expect(parseSshConfig('Host example.com').single.hostName, 'example.com');
    });

    test('Match blocks are stepped over', () {
      final hosts = parseSshConfig('''
Host a
  User one
Match host a
  User two
  Port 9
Host b
''');

      expect(hosts.map((h) => h.alias), ['a', 'b']);
      expect(hosts[0].user, 'one');
      expect(hosts[1].port, 22);
    });
  });

  group('ProxyJump', () {
    test('names the host a machine is reached through', () {
      final hosts = parseSshConfig('''
Host inside
  ProxyJump bastion
Host bastion
  HostName 10.0.0.1
Host plain
  ProxyJump none
''');
      expect(hosts.map((h) => h.alias), ['inside', 'bastion', 'plain']);
      expect(hosts[0].jump, 'bastion');
      expect(hosts[1].jump, isNull);
      expect(hosts[2].jump, isNull);
    });

    test('an address written out becomes a host of its own', () {
      final hosts = parseSshConfig('''
Host inside
  ProxyJump ops@gate.example:2200,second.example

Host *
  User me
''');
      expect(hosts.map((h) => h.alias), [
        'inside',
        'ops@gate.example:2200',
        'second.example',
      ]);
      expect(hosts[0].jump, 'second.example');
      expect(hosts[2].jump, 'ops@gate.example:2200');
      expect(hosts[1].name, 'gate.example');
      expect(hosts[1].hostName, 'gate.example');
      expect((hosts[1].user, hosts[1].port), ('ops', 2200));
      expect((hosts[2].user, hosts[2].port), ('me', 22));
    });
  });

  group('readSshConfigCandidates', () {
    late Directory home;

    setUp(() async {
      home = await Directory.systemTemp.createTemp('termphin_ssh_config');
      await Directory('${home.path}/.ssh').create();
    });

    tearDown(() => home.delete(recursive: true));

    Future<void> write(String name, String content) =>
        File('${home.path}/.ssh/$name').writeAsString(content);

    test('no config means nothing to offer', () async {
      expect(await readSshConfigCandidates(home: home.path), isEmpty);
    });

    test('pairs a host with the key it names, or the default one', () async {
      await write('work', 'WORK KEY');
      await write('id_ed25519', 'DEFAULT KEY');
      await write('config', '''
Host web
  User root
  IdentityFile ~/.ssh/work
Host pi
''');

      final found = await readSshConfigCandidates(
        home: home.path,
        localUser: 'me',
      );

      expect(found[0].importable, isTrue);
      expect(found[0].keyPem, 'WORK KEY');
      expect(found[0].username, 'root');
      expect(found[1].importable, isTrue);
      expect(found[1].keyPem, 'DEFAULT KEY');
      expect(found[1].username, 'me');
    });

    test('says why a host cannot come in as it is', () async {
      await write('config', '''
Host nokey
Host gone
  IdentityFile ~/.ssh/missing
Host mine
  User me
  IdentityFile ~/.ssh/key
''');
      await write('key', 'KEY');

      final found = await readSshConfigCandidates(
        home: home.path,
        localUser: 'me',
        existing: {sshConfigIdentity('me', 'mine', 22)},
      );

      expect(found[0].problem, SshConfigProblem.noKey);
      expect(found[1].problem, SshConfigProblem.unreadableKey);
      expect(found[2].problem, SshConfigProblem.alreadyAdded);
    });
  });

  group('readSshConfigCandidates with more than a key', () {
    late Directory home;

    setUp(() async {
      home = await Directory.systemTemp.createTemp('termphin_ssh_config');
      await Directory('${home.path}/.ssh').create();
    });

    tearDown(() => home.delete(recursive: true));

    Future<void> write(String name, String content) =>
        File('${home.path}/.ssh/$name').writeAsString(content);

    test(
      'a certificate is read from its file, or from beside the key',
      () async {
        await write('one', 'ONE');
        await write('one-cert.pub', firstCertificate);
        await write('two', 'TWO');
        await write('signed.pub', firstCertificate);
        await write('config', '''
Host a
  IdentityFile ~/.ssh/one
Host b
  IdentityFile ~/.ssh/two
  CertificateFile ~/.ssh/signed.pub
Host c
  IdentityFile ~/.ssh/two
''');
        final found = await readSshConfigCandidates(
          home: home.path,
          localUser: 'me',
        );
        expect(found[0].certificate, isNotNull);
        expect(found[1].certificate, isNotNull);
        expect(found[2].certificate, isNull);
      },
    );

    test('a host behind one that cannot come in is not offered', () async {
      await write('key', 'KEY');
      await write('config', '''
Host inside
  IdentityFile ~/.ssh/key
  ProxyJump gate
Host gate
  IdentityFile ~/.ssh/missing
''');
      final found = await readSshConfigCandidates(
        home: home.path,
        localUser: 'me',
      );
      expect(found[0].problem, SshConfigProblem.jumpHost);
      expect(found[1].problem, SshConfigProblem.unreadableKey);
    });
  });

  group('sshHomeDirectory', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('a sandboxed Mac app reads the real home, not its container', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      expect(
        sshHomeDirectory({
          'HOME': '/Users/ana/Library/Containers/dev.termphin/Data',
          'USER': 'ana',
        }),
        '/Users/ana',
      );
    });

    test('a Snap reads SNAP_REAL_HOME, not its container HOME', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      expect(
        sshHomeDirectory({
          'HOME': '/home/ana/snap/termphin/12',
          'SNAP_REAL_HOME': '/home/ana',
          'USER': 'ana',
        }),
        '/home/ana',
      );
    });

    test('elsewhere HOME is the home', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      expect(
        sshHomeDirectory({'HOME': '/home/ana', 'USER': 'ana'}),
        '/home/ana',
      );
    });

    test('Windows names it USERPROFILE', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(
        sshHomeDirectory({'USERPROFILE': r'C:\Users\ana'}),
        r'C:\Users\ana',
      );
    });
  });
}
