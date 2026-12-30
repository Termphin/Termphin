@Tags(['live'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/services/ssh/ssh_prompts.dart';
import 'package:termphin/services/ssh/ssh_service.dart';

import 'live_env.dart';

/// What a sign-in that does not come off is called, by the real client
/// against a real sshd: dartssh2 wraps most of them in one and the same
/// error, and a refusal taken for a lost network would be retried.
///
/// Needs TERMPHIN_LIVE_SSH_PORT.
final _portEnv = Platform.environment['TERMPHIN_LIVE_SSH_PORT'];

void main() {
  setUpAll(initLiveEnv);

  Future<SshFailureReason> failure({
    required HostKeyPrompt? prompt,
    String password = 'testpass',
  }) async {
    final service = SshService();
    addTearDown(service.disconnect);
    try {
      await service.connect(
        SshProfile(
          id: 'live-sign-in',
          name: 'live-sign-in',
          host: 'localhost',
          port: int.parse(_portEnv!),
          username: 'tester',
          authMethod: AuthMethod.password,
          password: password,
          createdAt: DateTime.now(),
        ),
        onHostKeyPrompt: prompt,
      );
    } catch (error) {
      return SshFailureReason.of(error);
    }
    throw StateError('signed in');
  }

  group('sign-in', skip: _portEnv == null, () {
    test('with the host key turned down', () async {
      expect(
        await failure(prompt: (_) async => HostKeyAnswer.refuse),
        SshFailureReason.hostKeyRejected,
      );
    });

    test('with nobody to ask about the host key', () async {
      expect(await failure(prompt: null), SshFailureReason.hostKeyRejected);
    });

    test('with a wrong password', () async {
      expect(
        await failure(prompt: acceptHostKey, password: 'nope'),
        SshFailureReason.authFailed,
      );
    });
  });
}
