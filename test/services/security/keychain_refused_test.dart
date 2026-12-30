import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/models/known_host.dart';
import 'package:termphin/models/saved_password.dart';
import 'package:termphin/models/ssh_key.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/services/security/secret_cipher.dart';
import 'package:termphin/services/storage/known_hosts_store.dart';
import 'package:termphin/services/storage/password_storage.dart';
import 'package:termphin/services/storage/profile_storage.dart';
import 'package:termphin/services/storage/ssh_key_storage.dart';

import '../../support/secure_storage_channel.dart';

/// A Mac asks for the login password before it hands the master key over, and
/// the user can say no. A locked iPhone refuses it on its own. Neither means
/// the key is gone.
void main() {
  late Map<String, String> keychain;
  late bool refuses;
  late DateTime now;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    SharedPreferences.setMockInitialValues({});
    refuses = false;
    now = DateTime.utc(2026, 12, 30, 18, 56);
    keychain = mockSecureStorage(refuses: () => refuses);
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  SecretCipher launch() => SecretCipher(store: const KeystoreMasterKeyStore());

  final day = DateTime.utc(2026, 12, 1);

  SshProfile machine() => SshProfile(
    id: 'machine',
    name: 'box',
    host: 'example.com',
    port: 22,
    username: 'me',
    authMethod: AuthMethod.password,
    password: 'hunter2',
    createdAt: day,
    updatedAt: day,
  );

  test('the stored key is never written over', () async {
    final sealed = await launch().seal('hunter2', aad: 'x');
    final stored = Map.of(keychain);
    refuses = true;

    final cipher = launch();
    await expectLater(cipher.seal('other', aad: 'y'), throwsA(anything));

    expect(keychain, stored);
    refuses = false;
    expect(await launch().open(sealed, aad: 'x'), 'hunter2');
  });

  test('the same run reads the key once it is handed over', () async {
    final sealed = await launch().seal('hunter2', aad: 'x');
    refuses = true;

    await withClock(Clock(() => now), () async {
      final cipher = launch();
      await expectLater(cipher.open(sealed, aad: 'x'), throwsA(anything));
      refuses = false;
      now = now.add(const Duration(minutes: 1));
      expect(await cipher.open(sealed, aad: 'x'), 'hunter2');
    });
  });

  test('one refusal is not followed by a prompt for every record', () async {
    final sealed = await launch().seal('hunter2', aad: 'x');
    var asked = 0;
    mockSecureStorage(
      refuses: () {
        asked++;
        return true;
      },
    );

    final cipher = launch();
    for (var i = 0; i < 5; i++) {
      await expectLater(cipher.open(sealed, aad: 'x'), throwsA(anything));
    }

    expect(asked, 1);
  });

  test('machines, keys and passwords stay listed, and an edit made '
      'meanwhile keeps their secrets', () async {
    final before = launch();
    await ProfileStorage(cipher: before).saveProfiles([machine()]);
    await SshKeyStorage(cipher: before).saveKeys([
      SshKey(
        id: 'key',
        name: 'laptop',
        keyType: SshKeyType.ed25519,
        privateKeyPem: 'PEM',
        publicKeyOpenSSH: 'ssh-ed25519 AAAA laptop',
        createdAt: day,
        group: '',
      ),
    ]);
    await PasswordStorage(cipher: before).savePasswords([
      SavedPassword(
        id: 'pw',
        name: 'sudo',
        secret: 'letmein',
        profileIds: const ['machine'],
        createdAt: day,
        updatedAt: day,
      ),
    ]);
    refuses = true;

    final refused = launch();
    final profiles = ProfileStorage(cipher: refused);
    final keys = SshKeyStorage(cipher: refused);
    final passwords = PasswordStorage(cipher: refused);
    final listed = (await profiles.loadProfiles()).single;
    await profiles.updateProfile(listed.copyWith(name: 'renamed'));
    await keys.updateKey((await keys.loadKeys()).single);
    await passwords.forgetProfile('machine');
    refuses = false;

    final after = launch();
    final profile = (await ProfileStorage(cipher: after).loadProfiles()).single;
    expect(profile.name, 'renamed');
    expect(profile.password, 'hunter2');
    expect(
      (await SshKeyStorage(cipher: after).loadKeys()).single.privateKeyPem,
      'PEM',
    );
    final password = (await PasswordStorage(
      cipher: after,
    ).loadPasswords()).single;
    expect(password.secret, 'letmein');
    expect(password.profileIds, isEmpty);
  });

  test('pinned host keys are not replaced by an empty list', () async {
    KnownHost host(String name) => KnownHost(
      host: name,
      port: 22,
      keyType: 'ssh-ed25519',
      fingerprint: 'SHA256:$name',
      addedAt: day,
    );
    await KnownHostsStore(cipher: launch()).trust(host('one'));
    refuses = true;

    await expectLater(
      KnownHostsStore(cipher: launch()).trust(host('two')),
      throwsA(anything),
    );
    refuses = false;

    final hosts = await KnownHostsStore(cipher: launch()).entries();
    expect(hosts.map((entry) => entry.host), ['one']);
  });
}
