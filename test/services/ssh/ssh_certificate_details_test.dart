import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/ssh/ssh_certificate_details.dart';

import '../../support/certificates.dart';
import '../../support/fixtures.dart';

void main() {
  CertificateProblem? problemOf(String text) {
    try {
      SshCertificateDetails.parse(text);
      return null;
    } on CertificateFormatException catch (error) {
      return error.problem;
    }
  }

  test('reads what the certificate says', () {
    final details = SshCertificateDetails.parse('\n$firstCertificate\n');

    expect(details.name, 'anna@acme');
    expect(details.principals, ['deploy', 'root']);
    expect(details.validAfter, DateTime.utc(2026));
    expect(details.validBefore, DateTime.utc(2026, 4));
    expect(details.line, firstCertificate);
    expect(details.authority, '5JXHcPaiRJn2u7IE/s6lF2mDRF67W3BPS3lExU9ppTI');
  });

  test('forever has neither a start nor an end', () {
    final details = SshCertificateDetails.parse(foreverCertificate);

    expect(details.principals, isEmpty);
    expect(details.validAfter, isNull);
    expect(details.validBefore, isNull);
    expect(details.validityAt(DateTime.utc(2100)), CertificateValidity.valid);
  });

  test('knows its own key, of every type, and no other', () {
    for (final (certificate, key) in [
      (firstCertificate, certifiedPublicKey),
      (rsaCertificate, rsaPublicKey),
      (ecdsaCertificate, ecdsaPublicKey),
    ]) {
      final details = SshCertificateDetails.parse(certificate);
      expect(details.certifies('$key comment'), isTrue);
      expect(details.certifies(otherPublicKey), isFalse);
      expect(details.certifies(''), isFalse);
    }
  });

  test('says why a text is not a usable certificate', () {
    expect(problemOf(unencryptedEd25519Pem), CertificateProblem.privateKey);
    expect(problemOf(certifiedPublicKey), CertificateProblem.publicKey);
    expect(problemOf(hostCertificate), CertificateProblem.hostCertificate);
    expect(
      problemOf('sk-ssh-ed25519@openssh.com-cert-v01@openssh.com AAAA'),
      CertificateProblem.unsupportedKey,
    );
    for (final text in [
      'hello',
      '',
      'ssh-ed25519-cert-v01@openssh.com',
      'ssh-ed25519-cert-v01@openssh.com !!!',
      firstCertificate.replaceFirst('ssh-ed25519', 'ssh-rsa'),
      '${firstCertificate.split(' ').first} '
          '${firstCertificate.split(' ')[1].substring(0, 200)}',
    ]) {
      expect(problemOf(text), CertificateProblem.unreadable, reason: text);
    }
  });

  test('warns only over the last fifth of its life, two weeks at most', () {
    final details = SshCertificateDetails.parse(firstCertificate);
    CertificateValidity at(DateTime now) => details.validityAt(now);

    expect(at(DateTime.utc(2025, 12, 31)), CertificateValidity.notYet);
    expect(at(DateTime.utc(2026)), CertificateValidity.valid);
    expect(at(DateTime.utc(2026, 3, 17)), CertificateValidity.valid);
    expect(at(DateTime.utc(2026, 3, 19)), CertificateValidity.expiringSoon);
    expect(at(DateTime.utc(2026, 4)), CertificateValidity.expired);

    final short = SshCertificateDetails.parse(stagingCertificate);
    expect(
      short.validityAt(DateTime.utc(2026, 1, 22)),
      CertificateValidity.valid,
    );
    expect(
      short.validityAt(DateTime.utc(2026, 1, 27)),
      CertificateValidity.expiringSoon,
    );
  });
}
