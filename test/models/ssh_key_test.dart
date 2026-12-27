import 'package:flutter_test/flutter_test.dart';

import 'package:termphin/models/ssh_key.dart';

import '../support/certificates.dart';
import '../support/fixtures.dart';
import '../support/public_keys.dart';

void main() {
  group('SshKey', () {
    test('round-trips through JSON and encoded storage', () {
      final key = sshKeyFixture(
        keyType: SshKeyType.rsa4096,
        updatedAt: DateTime.utc(2026, 4, 5),
      );

      final decoded = SshKey.decode(key.encode());

      expect(decoded.toJson(), key.toJson());
    });

    test('falls back to ed25519 and createdAt for legacy data', () {
      final json = sshKeyFixture().toJson()
        ..['keyType'] = 'unsupported'
        ..remove('updatedAt');

      final key = SshKey.fromJson(json);

      expect(key.keyType, SshKeyType.ed25519);
      expect(key.updatedAt, key.createdAt);
      expect(key.group, 'General');
      expect(key.toJson().containsKey('tags'), isFalse);
    });

    test(
      'legacy tags read back as first tag as group and toJson never outputs tags',
      () {
        final json = sshKeyFixture().toJson()
          ..remove('group')
          ..['tags'] = ['prod', 'eu'];

        final key = SshKey.fromJson(json);
        expect(key.group, 'prod');
        expect(key.toJson().containsKey('tags'), isFalse);
        expect(key.toJson()['group'], 'prod');
      },
    );

    test('copyWith replaces selected fields', () {
      final original = sshKeyFixture();
      final updated = original.copyWith(
        name: 'Renamed',
        keyType: SshKeyType.rsa2048,
        updatedAt: DateTime.utc(2026, 6, 7),
      );

      expect(updated.name, 'Renamed');
      expect(updated.keyType, SshKeyType.rsa2048);
      expect(updated.privateKeyPem, original.privateKeyPem);
      expect(updated.updatedAt, DateTime.utc(2026, 6, 7));
    });

    test('is named after the key itself, not the type stored with it', () {
      for (final (publicKey, label) in [
        (certifiedPublicKey, 'ed25519'),
        (rsaPublicKey, 'rsa 2048'),
        (rsa3072PublicKey, 'rsa 3072'),
        (rsa4096PublicKey, 'rsa 4096'),
        (ecdsaPublicKey, 'ecdsa 256'),
        (ecdsa384PublicKey, 'ecdsa 384'),
        (ecdsa521PublicKey, 'ecdsa 521'),
      ]) {
        final key = sshKeyFixture(
          keyType: SshKeyType.rsa2048,
          publicKeyOpenSSH: '$publicKey laptop',
        );
        expect(key.typeLabel, label);
      }
    });

    test('is named by the stored type when its public half says nothing', () {
      for (final broken in [
        '',
        'ssh-rsa',
        'ssh-rsa AAAA',
        'ssh-rsa !',
        'x y',
      ]) {
        final key = sshKeyFixture(
          keyType: SshKeyType.rsa4096,
          publicKeyOpenSSH: broken,
        );
        expect(key.typeLabel, 'rsa 4096', reason: broken);
      }
    });

    test('formats key labels and dates', () {
      expect(SshKeyType.ed25519.label, 'ed25519');
      expect(SshKeyType.rsa2048.label, 'rsa 2048');
      expect(SshKeyType.rsa4096.label, 'rsa 4096');
      expect(
        sshKeyFixture(createdAt: DateTime.utc(2026, 12, 9)).formattedDate,
        'Dec 9, 2026',
      );
    });
  });
}
