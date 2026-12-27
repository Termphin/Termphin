import 'package:clock/clock.dart';
import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/models/ssh_certificate.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/services/ssh/ssh_certificate_details.dart';
import 'package:termphin/services/ssh/ssh_service.dart';
import 'package:termphin/services/storage/certificate_storage.dart';

import '../../support/certificates.dart';
import '../../support/fakes.dart';
import '../../support/fixtures.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  SshCertificate certificate(String line, {String keyId = 'key-1'}) =>
      SshCertificate.forKey(keyId, SshCertificateDetails.parse(line));

  final keys = FakeSshKeyStorage([
    sshKeyFixture(
      privateKeyPem: unencryptedEd25519Pem,
      publicKeyOpenSSH: certifiedPublicKey,
    ),
  ]);

  SshProfile machine({String username = 'deploy', String? keyId = 'key-1'}) =>
      profileFixture(
        username: username,
        authMethod: AuthMethod.privateKey,
        sshKeyId: keyId,
        privateKey: keyId == null ? unencryptedEd25519Pem : null,
      );

  /// The certificates' names in the order offered, "key" for the plain key.
  Future<List<String>> offered(SshProfile profile, DateTime now) async {
    final identities = await withClock(
      Clock.fixed(now),
      () => resolveIdentities(profile, keyStorage: keys),
    );
    return [
      for (final identity in identities!)
        identity is SSHCertificateIdentity
            ? SshCertificateDetails.parse(
                '${identity.type} '
                '${certificateBlob(identity)}',
              ).name
            : 'key',
    ];
  }

  test('a key without certificates is offered alone', () async {
    expect(await offered(machine(), DateTime.utc(2026, 1, 15)), ['key']);
  });

  test('the certificate naming the user goes first, the key after', () async {
    await CertificateStorage().putAll([
      certificate(stagingCertificate),
      certificate(firstCertificate),
      certificate(rsaCertificate),
      certificate(foreverCertificate, keyId: 'another-key'),
    ]);

    final now = DateTime.utc(2026, 1, 15);
    expect(await offered(machine(username: 'tester'), now), [
      'anna@staging',
      'key',
    ]);
  });

  test('one out of date is only tried after the key', () async {
    await CertificateStorage().putAll([
      certificate(stagingCertificate),
      certificate(firstCertificate),
    ]);

    expect(await offered(machine(), DateTime.utc(2026, 1, 15)), [
      'anna@acme',
      'anna@staging',
      'key',
    ]);
    expect(await offered(machine(), DateTime.utc(2026, 2, 15)), [
      'anna@acme',
      'key',
      'anna@staging',
    ]);
  });

  test('a key pasted into the machine has no certificates', () async {
    await CertificateStorage().put(certificate(foreverCertificate));

    expect(await offered(machine(keyId: null), DateTime.utc(2026)), ['key']);
  });

  test('expired only when no certificate of the key is in date', () async {
    Future<bool> expiredAt(DateTime now, [SshProfile? profile]) => withClock(
      Clock.fixed(now),
      () => certificatesExpired(profile ?? machine()),
    );

    expect(await expiredAt(DateTime.utc(2030)), isFalse);
    await CertificateStorage().putAll([
      certificate(stagingCertificate),
      certificate(firstCertificate),
    ]);
    expect(await expiredAt(DateTime.utc(2026, 2, 15)), isFalse);
    expect(await expiredAt(DateTime.utc(2026, 4, 2)), isTrue);
    expect(
      await expiredAt(DateTime.utc(2026, 4, 2), machine(keyId: null)),
      isFalse,
    );
  });
}

String certificateBlob(SSHCertificateIdentity identity) =>
    [firstCertificate, stagingCertificate, foreverCertificate]
        .map((line) => line.split(' ')[1])
        .firstWhere(
          (blob) =>
              SSHCertificateIdentity.fromText(
                identity.key,
                'ssh-ed25519-cert-v01@openssh.com $blob',
              ).certificate.join() ==
              identity.certificate.join(),
        );
