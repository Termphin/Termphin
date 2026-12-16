import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/security/aead.dart';
import 'package:termphin/services/sync/sync_crypto.dart';
import 'package:termphin/services/sync/sync_engine.dart';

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

/// The key as an app from before hidden records opens it: under the one AAD
/// it ever knew.
class _OldKey extends SyncKey {
  _OldKey(super.bytes);

  @override
  Map<String, Object?>? open(
    String ciphertext, {
    required String uid,
    required String documentId,
  }) {
    final plain = openBytes(
      bytes,
      ciphertext,
      aad: 'termphin-sync/$uid/$documentId',
    );
    if (plain == null) return null;
    return (jsonDecode(utf8.decode(plain)) as Map).cast<String, Object?>();
  }
}

class _Device implements SyncLocal, SyncBaseStore {
  _Device({this.kinds, this.guarded = true, this.keeps});

  /// The kinds this device knows; null for all of them.
  final Set<String>? kinds;

  /// What this device makes of pulled data when it stores it, as a setting
  /// with a list of choices fills in the ones it knows and drops the ones it
  /// does not. Null stores the data as it came.
  final Map<String, Object?> Function(Map<String, Object?> data)? keeps;

  /// Whether it asks [stores] before pulling, as apps from before that
  /// question did not: they pulled any kind and dropped it in [upsert].
  final bool guarded;

  final records = <String, SyncRecord>{};
  Map<String, String> agreed = {};

  @override
  bool stores(String kind) => !guarded || _knows(kind);

  bool _knows(String kind) => kinds?.contains(kind) ?? true;

  void set(String id, Map<String, Object?> data, DateTime at) =>
      records['snippet/$id'] = SyncRecord(
        kind: 'snippet',
        id: id,
        data: data,
        updatedAt: at,
      );

  Map<String, Object?>? get(String id) => records['snippet/$id']?.data;

  @override
  Future<List<SyncRecord>> readAll() async => records.values.toList();

  @override
  Future<void> upsert(SyncRecord record) async {
    if (!_knows(record.kind)) return;
    records['${record.kind}/${record.id}'] = SyncRecord(
      kind: record.kind,
      id: record.id,
      data: keeps?.call(record.data) ?? record.data,
      updatedAt: record.updatedAt,
    );
  }

  @override
  Future<void> delete(String kind, String id) async =>
      records.remove('$kind/$id');

  @override
  Future<Map<String, String>> read() async => Map.of(agreed);

  @override
  Future<void> write(Map<String, String> hashes) async => agreed = hashes;
}

void main() {
  final key = SyncKey(Uint8List.fromList(List.generate(32, (i) => i)));
  final other = SyncKey(Uint8List.fromList(List.generate(32, (i) => 31 - i)));
  final t0 = DateTime.utc(2026, 11, 13, 20);
  late _Remote remote;
  late _Device a;
  late _Device b;

  setUp(() {
    remote = _Remote();
    a = _Device();
    b = _Device();
  });

  Future<SyncReport> sync(
    _Device device, {
    SyncKey? withKey,
    String uid = 'u1',
  }) => SyncEngine(
    key: withKey ?? key,
    uid: uid,
    remote: remote,
    local: device,
    base: device,
  ).run();

  test('a record made on one device reaches the other', () async {
    a.set('s1', {'name': 'deploy'}, t0);

    await sync(a);
    await sync(b);

    expect(b.get('s1'), {'name': 'deploy'});
  });

  test('a device that does not know a kind leaves its records alone, and '
      'takes them once it does', () async {
    a.records['password/p1'] = SyncRecord(
      kind: 'password',
      id: 'p1',
      data: {'name': 'sudo'},
      updatedAt: t0,
    );
    final old = _Device(kinds: {'snippet'});

    await sync(a);
    await sync(old);
    await sync(old);
    await sync(a);

    expect(a.records['password/p1']?.data, {'name': 'sudo'});
    expect(remote.docs.values.where((entry) => entry.deleted), isEmpty);

    final upgraded = _Device()..agreed = old.agreed;
    await sync(upgraded);
    expect(upgraded.records['password/p1']?.data, {'name': 'sudo'});
  });

  test('an app from before saved passwords cannot open them, so leaves them '
      'in the account, while it still syncs the rest', () async {
    a.records['password/p1'] = SyncRecord(
      kind: 'password',
      id: 'p1',
      data: {'name': 'sudo'},
      updatedAt: t0,
    );
    a.set('s1', {'name': 'deploy'}, t0);
    final old = _Device(kinds: {'snippet'}, guarded: false);
    final oldKey = _OldKey(key.bytes);

    await sync(a);
    final report = await sync(old, withKey: oldKey);
    await sync(old, withKey: oldKey);
    await sync(a);

    expect(report.unreadable, 1);
    expect(old.get('s1'), {'name': 'deploy'});
    expect(a.records['password/p1']?.data, {'name': 'sudo'});
    expect(remote.docs.values.where((entry) => entry.deleted), isEmpty);
  });

  test('a saved password deleted on one device goes on the other', () async {
    a.records['password/p1'] = SyncRecord(
      kind: 'password',
      id: 'p1',
      data: {'name': 'sudo'},
      updatedAt: t0,
    );
    await sync(a);
    await sync(b);
    expect(b.records['password/p1']?.data, {'name': 'sudo'});

    a.records.remove('password/p1');
    await sync(a);
    await sync(b);

    expect(b.records, isNot(contains('password/p1')));
    final old = _Device(kinds: {'snippet'}, guarded: false);
    expect(
      (await sync(old, withKey: _OldKey(key.bytes))).unreadable,
      1,
      reason: 'the deletion is hidden from old apps too',
    );
  });

  test('the store holds nothing it can read without the key', () async {
    a.set('s1', {'name': 'deploy', 'command': 'make release'}, t0);

    await sync(a);

    final stored = remote.docs.entries.single;
    expect(stored.key, isNot(contains('s1')));
    expect(stored.value.ciphertext, isNot(contains('deploy')));
    expect(stored.value.ciphertext, isNot(contains('snippet')));
  });

  test('a change on one side wins over an unchanged other', () async {
    a.set('s1', {'name': 'v1'}, t0);
    await sync(a);
    await sync(b);

    b.set('s1', {'name': 'v2'}, t0.add(const Duration(minutes: 1)));
    await sync(b);
    await sync(a);

    expect(a.get('s1'), {'name': 'v2'});
  });

  test(
    'a change made with an older clock still wins when it is the only one',
    () async {
      a.set('s1', {'name': 'v1'}, t0);
      await sync(a);
      await sync(b);

      b.set('s1', {'name': 'v2'}, t0.subtract(const Duration(days: 1)));
      await sync(b);
      await sync(a);

      expect(a.get('s1'), {'name': 'v2'});
    },
  );

  test('both sides changed: the later change wins on both', () async {
    a.set('s1', {'name': 'v1'}, t0);
    await sync(a);
    await sync(b);

    a.set('s1', {'name': 'from a'}, t0.add(const Duration(minutes: 1)));
    b.set('s1', {'name': 'from b'}, t0.add(const Duration(minutes: 2)));
    await sync(a);
    await sync(b);
    await sync(a);

    expect(a.get('s1'), {'name': 'from b'});
    expect(b.get('s1'), {'name': 'from b'});
  });

  test(
    'a device joining with its own untimed copy takes the account\'s',
    () async {
      final untimed = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
      a.set('s1', {'name': 'account'}, untimed);
      await sync(a);

      b.set('s1', {'name': 'defaults'}, untimed);
      await sync(b);

      expect(b.get('s1'), {'name': 'account'});
    },
  );

  test('a deletion reaches the other device', () async {
    a.set('s1', {'name': 'v1'}, t0);
    await sync(a);
    await sync(b);

    a.records.clear();
    final report = await sync(a);
    await sync(b);

    expect(report.deletedThere, 1);
    expect(b.get('s1'), isNull);
  });

  test('a record changed after the other side deleted it comes back', () async {
    a.set('s1', {'name': 'v1'}, t0);
    await sync(a);
    await sync(b);

    a.records.clear();
    await sync(a);
    b.set('s1', {'name': 'kept'}, t0.add(const Duration(minutes: 5)));
    await sync(b);
    await sync(a);

    expect(a.get('s1'), {'name': 'kept'});
  });

  test(
    'a deletion seen by a device that never had the record does nothing',
    () async {
      a.set('s1', {'name': 'v1'}, t0);
      await sync(a);
      a.records.clear();
      await sync(a);

      await sync(b);

      expect(b.records, isEmpty);
    },
  );

  test('a second sync with nothing changed moves nothing', () async {
    a.set('s1', {'name': 'v1'}, t0);
    await sync(a);

    final report = await sync(a);

    expect(report.pushed, 0);
    expect(report.pulled, 0);
  });

  test('two devices that each store a setting their own way stop sending it '
      'back and forth', () async {
    final epoch = DateTime.utc(1970);
    Map<String, Object?> dock(List<String> order) => {'order': order};
    List<String> orderOf(Map<String, Object?> data) =>
        (data['order']! as List).cast<String>();
    final newer = _Device(
      keeps: (data) => dock([
        ...orderOf(data),
        if (!orderOf(data).contains('passwords')) 'passwords',
      ]),
    );
    final older = _Device(
      keeps: (data) =>
          dock([...orderOf(data).where((action) => action != 'passwords')]),
    );
    SyncRecord setting(List<String> order) => SyncRecord(
      kind: 'setting',
      id: 'app.dock',
      data: dock(order),
      updatedAt: epoch,
    );
    older.records['setting/app.dock'] = setting(['paste', 'search']);
    newer.records['setting/app.dock'] = setting([
      'paste',
      'search',
      'passwords',
    ]);

    for (var round = 0; round < 3; round++) {
      await sync(older);
      await sync(newer);
    }
    final settled = [
      await sync(older),
      await sync(newer),
      await sync(older),
      await sync(newer),
    ];

    expect(settled.map((report) => report.pushed), everyElement(0));
    expect(settled.map((report) => report.pulled), everyElement(0));
    expect(orderOf(newer.records['setting/app.dock']!.data), [
      'paste',
      'search',
      'passwords',
    ]);
    expect(orderOf(older.records['setting/app.dock']!.data), [
      'paste',
      'search',
    ]);
  });

  test('the stored form of a pulled record is remembered beside its pulled '
      'hash, so an older app put back on the device reads the pulled one as '
      'it always did', () async {
    final pulled = SyncRecord(
      kind: 'setting',
      id: 'app.dock',
      data: {
        'order': ['paste'],
      },
      updatedAt: DateTime.utc(1970),
    );
    final stored = {
      'order': ['paste', 'passwords'],
    };
    final newer = _Device(keeps: (_) => stored);
    a.records['setting/app.dock'] = pulled;
    await sync(a);

    await sync(newer);

    final documentId = key.documentId('setting', 'app.dock');
    expect(newer.agreed, {
      documentId: pulled.hash,
      '${SyncBaseStore.storedFormPrefix}$documentId': contentHash(stored),
    });
  });

  test('a setting stored differently than it came is still sent when it is '
      'changed here', () async {
    final epoch = DateTime.utc(1970);
    final newer = _Device(
      keeps: (data) => {
        ...data,
        'order': [...(data['order']! as List), 'passwords'],
      },
    );
    a.records['setting/app.dock'] = SyncRecord(
      kind: 'setting',
      id: 'app.dock',
      data: {
        'order': ['paste'],
      },
      updatedAt: epoch,
    );
    await sync(a);
    await sync(newer);

    newer.records['setting/app.dock'] = SyncRecord(
      kind: 'setting',
      id: 'app.dock',
      data: {
        'order': ['search', 'passwords'],
      },
      updatedAt: t0,
    );
    final report = await sync(newer);
    await sync(a);

    expect(report.pushed, 1);
    expect(a.records['setting/app.dock']!.data, {
      'order': ['search', 'passwords'],
    });
  });

  test('records sealed with another passphrase are left alone', () async {
    a.set('s1', {'name': 'v1'}, t0);
    await sync(a);

    final report = await sync(b, withKey: other);

    expect(report.unreadable, 1);
    expect(b.records, isEmpty);
    expect(remote.docs, hasLength(1));
  });

  test('a record cannot be read as another account\'s', () async {
    a.set('s1', {'name': 'v1'}, t0);
    await sync(a, uid: 'u1');

    final report = await sync(b, uid: 'u2');

    expect(report.unreadable, 1);
  });

  test('the passphrase check tells a right key from a wrong one', () {
    final check = key.sealCheck('u1');

    expect(key.opensCheck('u1', check), isTrue);
    expect(other.opensCheck('u1', check), isFalse);
    expect(key.opensCheck('u2', check), isFalse);
  });

  test('a content hash ignores key order', () {
    expect(
      contentHash({
        'a': 1,
        'b': [1, 2],
      }),
      contentHash({
        'b': [1, 2],
        'a': 1,
      }),
    );
    expect(contentHash({'a': 1}), isNot(contentHash({'a': 2})));
  });
}
