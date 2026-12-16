import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/models/saved_password.dart';
import 'package:termphin/services/backup/backup_crypto.dart';
import 'package:termphin/services/backup/export_service.dart';
import 'package:termphin/services/storage/password_storage.dart';

import '../../support/secure_storage_channel.dart';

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
  late ExportService service;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockSecureStorage();
    service = ExportService();
  });

  test('exports saved passwords only with include passwords', () async {
    await PasswordStorage().savePasswords([passwordFixture()]);

    final withPasswords =
        jsonDecode(
              await service.exportToJson(
                const ExportOptions(includePasswords: true),
              ),
            )
            as Map<String, dynamic>;
    final withoutPasswords =
        jsonDecode(await service.exportToJson(const ExportOptions()))
            as Map<String, dynamic>;

    final exported = withPasswords['savedPasswords'] as List<dynamic>;
    expect((exported.single as Map<String, dynamic>)['secret'], 'hunter2');
    expect(withoutPasswords.containsKey('savedPasswords'), isFalse);
  });

  test('an import restores saved passwords with their secrets', () async {
    await PasswordStorage().savePasswords([
      passwordFixture(id: 'one', profileIds: const ['machine']),
    ]);
    final json = await service.exportToJson(
      const ExportOptions(includePasswords: true),
    );

    SharedPreferences.setMockInitialValues({});
    final preview = await service.inspect(json);
    expect(preview.savedPasswordCount, 1);
    expect(preview.savedPasswords.single.label, 'Password one');
    expect(preview.savedPasswords.single.exists, isFalse);

    final result = await service.importBackup(preview, const ImportOptions());

    expect(result.savedPasswords.added, 1);
    final restored = await PasswordStorage().loadPasswords();
    expect(restored.single.id, 'one');
    expect(restored.single.secret, 'hunter2');
    expect(restored.single.profileIds, ['machine']);
  });

  test('an import skips a saved password with the same id, or replaces it '
      'when asked', () async {
    await PasswordStorage().savePasswords([
      passwordFixture(id: 'same', secret: 'old'),
      passwordFixture(id: 'other', secret: 'kept'),
    ]);
    final preview = await service.inspect(
      jsonEncode({
        'format': kBackupFormat,
        'version': kBackupVersion,
        'savedPasswords': [passwordFixture(id: 'same', secret: 'new').toJson()],
      }),
    );

    final skipped = await service.importBackup(preview, const ImportOptions());
    expect(skipped.savedPasswords.skipped, 1);
    expect(
      (await PasswordStorage().getPassword('same'))?.secret,
      'old',
      reason: 'skipping clashes keeps what the device holds',
    );

    final result = await service.importBackup(
      preview,
      const ImportOptions(conflicts: ImportConflicts.replace),
    );

    expect(result.savedPasswords.replaced, 1);
    expect(result.savedPasswords.added, 0);
    final byId = {
      for (final password in await PasswordStorage().loadPasswords())
        password.id: password,
    };
    expect(byId['same']?.secret, 'new');
    expect(byId['other']?.secret, 'kept');
  });

  test('a sealed backup carries saved passwords too', () async {
    await PasswordStorage().savePasswords([passwordFixture()]);
    final sealed = await service.exportToJson(
      const ExportOptions(includePasswords: true),
      passphrase: 'correct horse',
    );

    expect(sealed, isNot(contains('hunter2')));
    final preview = await service.inspect(sealed, passphrase: 'correct horse');
    expect(preview.savedPasswordCount, 1);
  });
}
