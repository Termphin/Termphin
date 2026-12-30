import 'dart:async';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:termphin/models/saved_password.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/services/ssh/ssh_prompts.dart';
import 'package:termphin/services/ssh/ssh_service.dart';

import '../../support/fakes.dart';
import '../../support/fixtures.dart';

class _FakeSocket implements SSHSocket {
  @override
  Stream<Uint8List> get stream => const Stream.empty();

  @override
  StreamSink<List<int>> get sink => StreamController<List<int>>().sink;

  @override
  Future<void> get done => Future.value();

  @override
  Future<void> close() async {}

  @override
  Future<void> flush() async {}

  @override
  void destroy() {}
}

SSHUserInfoRequest requestFixture({
  String name = 'Two-factor',
  String instruction = 'Enter the code from your authenticator.',
  List<SSHUserInfoPrompt> prompts = const [],
}) => SSHUserInfoRequest(name, instruction, prompts);

void main() {
  late SshService service;

  setUp(() {
    service = SshService(
      socketConnector: (_, _, {required timeout}) async => _FakeSocket(),
    );
  });

  test('a round with no prompts is answered without asking anyone', () async {
    var asked = 0;
    final answers = await service.answerUserInfoRequest(
      requestFixture(),
      null,
      (_) async {
        asked++;
        return const [];
      },
    );

    expect(answers, isEmpty);
    expect(asked, 0);
  });

  test('the heading reaches the connection log', () async {
    final logged = <String>[];
    await service.answerUserInfoRequest(requestFixture(), logged.add, null);

    expect(logged.single, contains('Two-factor'));
    expect(logged.single, contains('authenticator'));
  });

  test('prompts are handed over with their echo flag intact', () async {
    KeyboardInteractiveRequest? seen;
    final answers = await service.answerUserInfoRequest(
      requestFixture(
        prompts: [
          SSHUserInfoPrompt('Password: ', false),
          SSHUserInfoPrompt('Code: ', true),
        ],
      ),
      null,
      (request) async {
        seen = request;
        return ['hunter2', '123456'];
      },
    );

    expect(seen?.questions.map((q) => q.prompt), ['Password: ', 'Code: ']);
    expect(seen?.questions.map((q) => q.echo), [false, true]);
    expect(answers, ['hunter2', '123456']);
  });

  test('no way to ask cancels the round instead of answering blanks', () async {
    final answers = await service.answerUserInfoRequest(
      requestFixture(prompts: [SSHUserInfoPrompt('Code: ', true)]),
      null,
      null,
    );

    expect(answers, isNull);
  });

  test('a cancelled prompt is passed through as a cancelled round', () async {
    final answers = await service.answerUserInfoRequest(
      requestFixture(prompts: [SSHUserInfoPrompt('Code: ', true)]),
      null,
      (_) async => null,
    );

    expect(answers, isNull);
  });

  group('withLinkedPassword', () {
    final storage = FakePasswordStorage([
      SavedPassword(
        id: 'pw-1',
        name: 'Office',
        secret: 'changed',
        createdAt: DateTime.utc(2026, 12, 24),
      ),
    ]);

    test('signs in with the saved password as it is now', () async {
      final profile = await withLinkedPassword(
        profileFixture(password: 'copy', savedPasswordId: 'pw-1'),
        passwords: storage,
      );
      expect(profile.password, 'changed');
    });

    test(
      'keeps the copy when the saved one is gone or none is linked',
      () async {
        final gone = await withLinkedPassword(
          profileFixture(password: 'copy', savedPasswordId: 'pw-9'),
          passwords: storage,
        );
        expect(gone.password, 'copy');
        final own = await withLinkedPassword(
          profileFixture(password: 'own'),
          passwords: storage,
        );
        expect(own.password, 'own');
      },
    );
  });

  group('passwordRequestFor', () {
    test('a saved password answers by itself', () async {
      var asked = false;
      final handler = passwordRequestFor(
        profileFixture(authMethod: AuthMethod.password, password: 'secret'),
        (_) async {
          asked = true;
          return const ['typed'];
        },
      );
      expect(await handler!(), 'secret');
      expect(asked, isFalse);
    });

    test(
      'without one the person is asked, the answer hidden as typed',
      () async {
        KeyboardInteractiveRequest? request;
        final handler = passwordRequestFor(
          quickConnectProfile(
            id: 'q',
            host: '10.0.0.5',
            port: 22,
            username: 'root',
          ),
          (asked) async {
            request = asked;
            return const ['typed'];
          },
        );
        expect(await handler!(), 'typed');
        expect(request!.questions.single.echo, isFalse);
        expect(request!.questions.single.prompt, contains('root@10.0.0.5'));
      },
    );

    test('a key or no sign-in never answers a password request', () {
      expect(
        passwordRequestFor(
          profileFixture(authMethod: AuthMethod.privateKey),
          (_) async => const ['x'],
        ),
        isNull,
      );
    });
  });

  test('a question names the machine whose server asks it', () async {
    final machine = profileFixture(id: 'bastion', name: 'Bastion');
    KeyboardInteractiveRequest? asked;
    final prompt = service.markingSignIn((request) async {
      asked = request;
      return const ['x'];
    }, machine);
    await prompt!(
      const KeyboardInteractiveRequest(
        name: '',
        instruction: '',
        questions: [
          KeyboardInteractiveQuestion(prompt: 'Password:', echo: false),
        ],
      ),
    );
    expect(asked!.machine?.id, 'bastion');
    expect(asked!.questions.single.prompt, 'Password:');
  });

  test('a refusal after a question is not blamed on the key alone', () async {
    final machine = profileFixture(authMethod: AuthMethod.privateKey);
    expect(service.refusedSignIn(machine), SshFailureReason.authFailed);
    await service.markingSignIn((_) async => const ['x'], machine)!(
      const KeyboardInteractiveRequest(
        name: '',
        instruction: '',
        questions: [
          KeyboardInteractiveQuestion(prompt: 'Password:', echo: false),
        ],
      ),
    );
    expect(service.refusedSignIn(machine), SshFailureReason.answerRefused);
    expect(
      service.refusedSignIn(profileFixture(authMethod: AuthMethod.password)),
      SshFailureReason.authFailed,
    );
  });

  test('an RSA key an old server cannot check is not called unauthorised', () {
    final machine = profileFixture(authMethod: AuthMethod.privateKey);
    SshFailureReason refused(String version, List<String> keyTypes) => service
        .refusedSignIn(machine, keyTypes: keyTypes, serverVersion: version);

    const old = 'SSH-2.0-OpenSSH_6.6.1p1 Ubuntu-2ubuntu2.13';
    expect(
      refused(old, ['rsa-sha2-512', 'rsa-sha2-256']),
      SshFailureReason.rsaKeyOldServer,
    );
    expect(refused(old, ['ssh-ed25519']), SshFailureReason.authFailed);
    for (final version in [
      'SSH-2.0-OpenSSH_7.2p2',
      'SSH-2.0-OpenSSH_10.0',
      'SSH-2.0-dropbear_2022.83',
    ]) {
      expect(refused(version, ['ssh-rsa']), SshFailureReason.authFailed);
    }
  });
}
