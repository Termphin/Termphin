@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/ssh_key.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/services/ssh/authorized_keys.dart';
import 'package:termphin/services/ssh/ssh_service.dart';
import 'package:termphin/services/ssh/ssh_session_manager.dart';
import 'package:termphin/services/storage/ssh_key_storage.dart';

import 'live_env.dart';

/// Copying a key to a real sshd: what ends up in `authorized_keys`, and that
/// the server then lets the key in.
///
/// Needs TERMPHIN_LIVE_SSH_PORT.
final _portEnv = Platform.environment['TERMPHIN_LIVE_SSH_PORT'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  setUpAll(initLiveEnv);

  final profile = SshProfile(
    id: 'live-copy-key',
    name: 'live-copy-key',
    host: 'localhost',
    port: int.parse(_portEnv ?? '22'),
    username: 'tester',
    authMethod: AuthMethod.password,
    password: 'testpass',
    createdAt: DateTime.now(),
  );

  SshSessionManager manager() =>
      SshSessionManager.test(serviceFactory: SshService.new)
        ..hostKeyPrompt = acceptHostKey;

  Future<String> shell(String command) async {
    final service = SshService();
    try {
      await service.connect(profile, onHostKeyPrompt: acceptHostKey);
      return utf8.decode(await service.client!.run(command));
    } finally {
      await service.disconnect();
    }
  }

  Future<SshKey> newKey(String name) =>
      SshKeyStorage().generateEd25519(name, group: 'General');

  group('copying a key', skip: _portEnv == null, () {
    setUp(() => shell('rm -rf ~/.ssh'));

    test('makes the file, and the key signs in', () async {
      final key = await newKey("it's a laptop");
      final result = await manager().copyKeyToServer(profile, key);

      expect(result, (outcome: KeyCopyOutcome.added, check: KeyCheck.works));
      expect(
        await shell(r'cd; stat -c %a .ssh .ssh/authorized_keys'),
        '700\n600\n',
      );
    });

    test('twice leaves one line', () async {
      final key = await newKey('once');
      await manager().copyKeyToServer(profile, key);
      final again = await manager().copyKeyToServer(profile, key);

      expect(again, (
        outcome: KeyCopyOutcome.alreadyThere,
        check: KeyCheck.works,
      ));
      expect(await shell('wc -l < ~/.ssh/authorized_keys'), '1\n');
    });

    test('keeps the keys there, the last line unfinished', () async {
      final first = await newKey('first');
      final second = await newKey('second');
      await shell(
        'mkdir -p ~/.ssh; printf %s ${"'${first.publicKeyOpenSSH}'"} '
        '> ~/.ssh/authorized_keys',
      );
      final result = await manager().copyKeyToServer(profile, second);

      expect(result.check, KeyCheck.works);
      expect(
        await shell('cat ~/.ssh/authorized_keys'),
        '${first.publicKeyOpenSSH}\n${second.publicKeyOpenSSH}\n',
      );
    });

    test('with another key to sign in, once', () async {
      final first = await newKey('first');
      final second = await newKey('second');
      await manager().copyKeyToServer(profile, first);
      final result = await manager().copyKeyToServer(
        profile.copyWith(
          authMethod: AuthMethod.privateKey,
          privateKey: first.privateKeyPem,
          clearPassword: true,
        ),
        second,
      );

      expect(result, (outcome: KeyCopyOutcome.added, check: KeyCheck.works));
    });

    test('a commented-out line does not count as the key', () async {
      final key = await newKey('off');
      await shell(
        'mkdir -p ~/.ssh; echo ${"'# ${key.publicKeyOpenSSH}'"} '
        '> ~/.ssh/authorized_keys',
      );
      final result = await manager().copyKeyToServer(profile, key);

      expect(result, (outcome: KeyCopyOutcome.added, check: KeyCheck.works));
    });

    test('says what the machine said when it cannot write', () async {
      final key = await newKey('no room');
      await shell('touch ~/.ssh');
      addTearDown(() => shell('rm -f ~/.ssh'));

      await expectLater(
        manager().copyKeyToServer(profile, key),
        throwsA(
          isA<KeyCopyException>()
              .having((e) => e.failure, 'failure', KeyCopyFailure.failed)
              .having((e) => e.detail, 'detail', contains('.ssh')),
        ),
      );
    });
  });
}
