import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/models/saved_password.dart';
import 'package:termphin/services/storage/password_storage.dart';
import 'package:termphin/services/sync/storage_sync_local.dart';
import 'package:termphin/services/sync/sync_engine.dart';

import '../../support/secure_storage_channel.dart';

void main() {
  late PasswordStorage passwords;
  late StorageSyncLocal local;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockSecureStorage();
    passwords = PasswordStorage();
    local = StorageSyncLocal(passwords: passwords);
  });

  SavedPassword password({String secret = 'hunter2'}) => SavedPassword(
    id: 'pw-1',
    name: 'sudo',
    secret: secret,
    profileIds: const ['machine'],
    createdAt: DateTime.utc(2026, 12, 1),
    updatedAt: DateTime.utc(2026, 12, 2),
  );

  test('saved passwords are read as password records', () async {
    await passwords.savePasswords([password()]);

    final records = await local.readAll();
    final record = records.singleWhere(
      (record) => record.kind == SyncKind.password,
    );

    expect(record.id, 'pw-1');
    expect(record.data['secret'], 'hunter2');
    expect(record.updatedAt, DateTime.utc(2026, 12, 2));
    expect(local.stores(SyncKind.password), isTrue);
  });

  test(
    'a password from the account is added, then updated, then deleted',
    () async {
      SyncRecord record(SavedPassword value) => SyncRecord(
        kind: SyncKind.password,
        id: value.id,
        data: value.toJson(),
        updatedAt: value.updatedAt,
      );

      await local.upsert(record(password()));
      expect((await passwords.getPassword('pw-1'))?.secret, 'hunter2');

      await local.upsert(record(password(secret: 'changed')));
      final all = await passwords.loadPasswords();
      expect(all, hasLength(1));
      expect(all.single.secret, 'changed');
      expect(all.single.profileIds, ['machine']);

      await local.delete(SyncKind.password, 'pw-1');
      expect(await passwords.loadPasswords(), isEmpty);
    },
  );
}
