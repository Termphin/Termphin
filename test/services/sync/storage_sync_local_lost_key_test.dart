import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/models/saved_password.dart';
import 'package:termphin/services/storage/password_storage.dart';
import 'package:termphin/services/sync/storage_sync_local.dart';
import 'package:termphin/services/sync/sync_crypto.dart';
import 'package:termphin/services/sync/sync_engine.dart';

import '../../support/fake_master_key_store.dart';
import '../../support/secure_storage_channel.dart';

class _Remote implements SyncRemote {
  final docs = <String, RemoteEntry>{};

  @override
  Future<Map<String, RemoteEntry>> fetchAll() async => Map.of(docs);

  @override
  Future<void> put(String documentId, RemoteEntry entry) async =>
      docs[documentId] = entry;

  @override
  Future<void> flush() async {}
}

class _Base implements SyncBaseStore {
  Map<String, String> agreed = {};

  @override
  Future<Map<String, String>> read() async => Map.of(agreed);

  @override
  Future<void> write(Map<String, String> hashes) async => agreed = hashes;
}

/// A device that lost its master key still lists every record, with the
/// secrets blank. To a sync those look like edits made here.
void main() {
  final key = SyncKey(Uint8List.fromList(List.generate(32, (i) => i)));
  final documentId = key.documentId(SyncKind.password, 'pw');
  late _Remote remote;
  late _Base base;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockSecureStorage();
    remote = _Remote();
    base = _Base();
  });

  PasswordStorage passwordsWith(int seed) => PasswordStorage(
    cipher: cipherFixture(store: FakeMasterKeyStore(), seed: seed),
  );

  Future<SyncReport> sync(PasswordStorage passwords) => SyncEngine(
    key: key,
    uid: 'me',
    remote: remote,
    local: StorageSyncLocal(passwords: passwords),
    base: base,
  ).run();

  Object? accountSecret() {
    final entry = remote.docs[documentId];
    if (entry == null) return null;
    final payload = key.open(
      entry.ciphertext,
      uid: 'me',
      documentId: documentId,
    );
    return (payload!['data']! as Map)['secret'];
  }

  final saved = SavedPassword(
    id: 'pw',
    name: 'sudo',
    secret: 'hunter2',
    profileIds: const [],
    createdAt: DateTime.utc(2026, 12, 1),
    updatedAt: DateTime.utc(2026, 12, 2),
  );

  test('the account keeps its copy and the device gets it back', () async {
    await passwordsWith(1).savePasswords([saved]);
    await sync(passwordsWith(1));
    expect(accountSecret(), 'hunter2');

    final lost = passwordsWith(2);
    await sync(lost);

    expect(accountSecret(), 'hunter2');
    expect((await lost.loadPasswords()).single.secret, 'hunter2');
  });

  test('an account copy that is blank itself settles it, so later edits '
      'here are sent', () async {
    final blank = saved.copyWith(secret: '');
    await passwordsWith(1).savePasswords([blank]);
    await sync(passwordsWith(1));
    await passwordsWith(1).savePasswords([saved]);
    final lost = passwordsWith(2);
    await sync(lost);

    await lost.updatePassword(
      blank.copyWith(name: 'root', updatedAt: DateTime.utc(2026, 12, 3)),
    );
    await sync(lost);

    expect((await lost.loadPasswords()).single.name, 'root');
  });

  test('a record the account does not have is not sent blank', () async {
    await passwordsWith(1).savePasswords([saved]);

    await sync(passwordsWith(2));

    expect(remote.docs.containsKey(documentId), isFalse);
  });
}
