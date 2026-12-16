import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:termphin/models/saved_password.dart';
import 'package:termphin/services/storage/password_storage.dart';

import '../../support/fake_master_key_store.dart';

Future<List<String>> storedRaw() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getStringList('saved_passwords_v1') ?? const [];
}

Future<List<Map<String, dynamic>>> storedPasswords() async {
  return [
    for (final raw in await storedRaw())
      jsonDecode(raw) as Map<String, dynamic>,
  ];
}

SavedPassword passwordFixture({
  String id = 'pw-1',
  String secret = 'hunter2',
  List<String> profileIds = const [],
}) {
  final now = DateTime.utc(2026, 1, 2, 3, 4, 5);
  return SavedPassword(
    id: id,
    name: 'Password $id',
    secret: secret,
    profileIds: profileIds,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late PasswordStorage storage;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    storage = PasswordStorage(cipher: cipherFixture());
  });

  test('saves, loads, finds, updates and deletes passwords', () async {
    await storage.addPassword(passwordFixture(id: 'first'));
    await storage.addPassword(passwordFixture(id: 'second'));

    expect((await storage.loadPasswords()).map((p) => p.id), [
      'first',
      'second',
    ]);
    expect((await storage.getPassword('second'))?.id, 'second');
    expect(await storage.getPassword('missing'), isNull);

    await storage.updatePassword(
      passwordFixture(id: 'first', secret: 'changed'),
    );
    expect((await storage.getPassword('first'))?.secret, 'changed');

    await storage.deletePassword('first');
    expect((await storage.loadPasswords()).map((p) => p.id), ['second']);
  });

  test('updating a missing password is refused', () async {
    await expectLater(
      storage.updatePassword(passwordFixture(id: 'missing')),
      throwsStateError,
    );
  });

  test('the secret is sealed at rest, the rest stays readable', () async {
    await storage.addPassword(
      passwordFixture(id: 'pw-1', profileIds: const ['machine']),
    );

    final raw = await storedPasswords();

    expect(raw.single['secret'], startsWith('enc:v1:'));
    expect(raw.single['name'], 'Password pw-1');
    expect(raw.single['profileIds'], ['machine']);
    expect((await storedRaw()).single, isNot(contains('hunter2')));
    expect((await storage.loadPasswords()).single.secret, 'hunter2');
  });

  test('passwords written before encryption are read, then resealed', () async {
    SharedPreferences.setMockInitialValues({
      'saved_passwords_v1': [jsonEncode(passwordFixture().toJson())],
    });

    expect((await storage.loadPasswords()).single.secret, 'hunter2');

    expect((await storedPasswords()).single['secret'], startsWith('enc:v1:'));
    expect((await storage.loadPasswords()).single.secret, 'hunter2');
  });

  test('forgetProfile drops the machine from every password', () async {
    await storage.addPassword(
      passwordFixture(id: 'one', profileIds: const ['gone', 'kept']),
    );
    await storage.addPassword(
      passwordFixture(id: 'two', profileIds: const ['gone']),
    );
    await storage.addPassword(
      passwordFixture(id: 'three', profileIds: const ['kept']),
    );

    await storage.forgetProfile('gone');

    final passwords = await storage.loadPasswords();
    expect(passwords.map((p) => p.id), ['one', 'two', 'three']);
    expect(passwords[0].profileIds, ['kept']);
    expect(passwords[1].profileIds, isEmpty);
    expect(passwords[2].profileIds, ['kept']);
    expect(passwords[1].updatedAt, DateTime.utc(2026, 1, 2, 3, 4, 5));
  });

  test('a lost master key leaves the password listed but empty', () async {
    await storage.addPassword(passwordFixture());

    final lost = PasswordStorage(cipher: cipherFixture(seed: 2));

    final passwords = await lost.loadPasswords();
    expect(passwords.single.name, 'Password pw-1');
    expect(passwords.single.secret, isEmpty);
  });
}
