import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/services/ssh/authorized_keys.dart';
import 'package:termphin/services/ssh/ssh_service.dart';
import 'package:termphin/services/ssh/ssh_session_manager.dart';

import '../../support/fixtures.dart';
import '../../support/ssh_fakes.dart';

SSHRunResult _said(String stdout, {String stderr = '', int exitCode = 0}) {
  final out = Uint8List.fromList(utf8.encode(stdout));
  return SSHRunResult(
    output: out,
    stdout: out,
    stderr: Uint8List.fromList(utf8.encode(stderr)),
    exitCode: exitCode,
    exitSignal: null,
  );
}

Matcher _fails(KeyCopyFailure failure) => throwsA(
  isA<KeyCopyException>().having((e) => e.failure, 'failure', failure),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('authorizedKeyLine', () {
    test('keeps the key and its name', () {
      expect(
        authorizedKeyLine('  ssh-ed25519 AAAA+/== my   laptop \n'),
        'ssh-ed25519 AAAA+/== my laptop',
      );
    });

    test('drops from the name what a shell would read', () {
      expect(
        authorizedKeyLine("ssh-rsa AAAA it's \$(rm) `x` !! \"q\" a\\b"),
        'ssh-rsa AAAA its (rm) x  q ab',
      );
    });

    test('refuses what is not a public key', () {
      for (final text in ['', 'ssh-ed25519', "ssh-ed25519 AA'; rm -rf ~"]) {
        expect(
          () => authorizedKeyLine(text),
          _fails(KeyCopyFailure.invalidKey),
        );
      }
    });
  });

  test('the command is one line, which csh needs', () {
    expect(
      addAuthorizedKeyCommand('ssh-ed25519 AAAA laptop'),
      isNot(contains('\n')),
    );
  });

  group('copyKeyToServer', () {
    late FakeSshBackend backend;
    late SshSessionManager manager;
    final machine = profileFixture(
      authMethod: AuthMethod.password,
      password: 'secret',
    );

    setUp(() {
      backend = FakeSshBackend()
        ..runWithResult = (_) async => _said('motd\ntermphin-key=added\n');
      manager = SshSessionManager.test(serviceFactory: backend.createService)
        ..keyboardInteractivePrompt = (_) async => null;
    });

    test('checks with the key alone, and asks nothing', () async {
      final result = await manager.copyKeyToServer(machine, sshKeyFixture());

      expect(result, (outcome: KeyCopyOutcome.added, check: KeyCheck.works));
      expect(backend.signIns, hasLength(2));
      expect(backend.signIns.first.profile.password, 'secret');
      final check = backend.signIns.last;
      expect(check.asks, isFalse);
      expect(check.profile.authMethod, AuthMethod.privateKey);
      expect(check.profile.privateKey, 'private-pem');
      expect(check.profile.password, isNull);
      expect(check.profile.host, machine.host);
      expect(
        backend.calls.where((call) => call.method == 'disconnect'),
        hasLength(2),
      );
    });

    test('says the key was there already', () async {
      backend.runWithResult = (_) async => _said('termphin-key=present\n');
      final result = await manager.copyKeyToServer(machine, sshKeyFixture());

      expect(result.outcome, KeyCopyOutcome.alreadyThere);
    });

    test('tells a key not let in from a check that failed', () async {
      Future<KeyCheck> checkFailing(SshFailureReason reason) async {
        backend.connectErrorFor = (profile) =>
            profile.authMethod == AuthMethod.privateKey
            ? SshConnectException(reason, 'no')
            : null;
        return (await manager.copyKeyToServer(machine, sshKeyFixture())).check;
      }

      expect(await checkFailing(SshFailureReason.authFailed), KeyCheck.refused);
      expect(await checkFailing(SshFailureReason.timeout), KeyCheck.unknown);
    });

    test('writes nothing on a Windows machine', () async {
      backend.remoteVersion = 'SSH-2.0-OpenSSH_for_Windows_9.5';

      await expectLater(
        manager.copyKeyToServer(machine, sshKeyFixture()),
        _fails(KeyCopyFailure.windows),
      );
      expect(
        backend.calls.where((call) => call.method == 'runWithResult'),
        isEmpty,
      );
    });

    test("passes on the machine's own words when it did not work", () async {
      backend.runWithResult = (_) async =>
          _said('', stderr: 'Read-only file system\n', exitCode: 1);

      await expectLater(
        manager.copyKeyToServer(machine, sshKeyFixture()),
        throwsA(
          isA<KeyCopyException>().having(
            (e) => e.detail,
            'detail',
            'Read-only file system',
          ),
        ),
      );
      expect(backend.signIns, hasLength(1));
    });
  });
}
