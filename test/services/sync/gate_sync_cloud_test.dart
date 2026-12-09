import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/gate/gate_client.dart';
import 'package:termphin/services/sync/gate_sync_cloud.dart';
import 'package:termphin/services/sync/sync_engine.dart';
import 'package:termphin/services/sync/sync_service.dart';

import '../../support/gate_fakes.dart';

class _BrokenCache implements GateCacheStore {
  @override
  Future<GateRecordCache> read(String uid) async => GateRecordCache.empty();

  @override
  Future<void> write(String uid, GateRecordCache cache) =>
      throw const FileSystemException('disk full');

  @override
  Future<void> delete(String uid) async {}
}

class _MemoryCache implements GateCacheStore {
  final copies = <String, GateRecordCache>{};

  @override
  Future<GateRecordCache> read(String uid) async =>
      GateRecordCache.fromJson(copies[uid]?.toJson());

  @override
  Future<void> write(String uid, GateRecordCache cache) async =>
      copies[uid] = GateRecordCache.fromJson(cache.toJson());

  @override
  Future<void> delete(String uid) async => copies.remove(uid);
}

Map<String, Object?> page(
  List<(String, String)> records, {
  required String cursor,
  bool reset = false,
  bool more = false,
}) => {
  'records': [
    for (final (id, text) in records)
      {'id': id, 'ciphertext': text, 'deleted': false},
  ],
  'cursor': cursor,
  'reset': reset,
  'more': more,
};

void main() {
  late FakeGate gate;
  late _MemoryCache cache;
  late StreamController<GateChange> signals;
  late GateSyncCloud cloud;

  setUp(() {
    gate = FakeGate();
    cache = _MemoryCache();
    signals = StreamController<GateChange>.broadcast();
    cloud = GateSyncCloud(
      client: gate.client,
      cache: cache,
      signals: signals.stream,
    );
  });

  tearDown(() => signals.close());

  test('a second sync asks only for what came after the first', () async {
    final answers = [
      page([('a', '1'), ('b', '2')], cursor: 'e.2', reset: true),
      page([('b', '3')], cursor: 'e.3'),
    ];
    gate.respond = (_) => (status: 200, body: answers.removeAt(0));
    final first = await cloud.records('u1').fetchAll();
    final second = await cloud.records('u1').fetchAll();
    expect(gate.requests.map((r) => r.url.queryParameters['since']), [
      '',
      'e.2',
    ]);
    expect(first.keys, unorderedEquals(['a', 'b']));
    expect(second['a']!.ciphertext, '1');
    expect(second['b']!.ciphertext, '3');
  });

  test('the copy read survives a relaunch', () async {
    gate.respond = (_) =>
        (status: 200, body: page([('a', '1')], cursor: 'e.1', reset: true));
    await cloud.records('u1').fetchAll();
    gate.respond = (_) => (status: 200, body: page([], cursor: 'e.1'));
    final relaunched = GateSyncCloud(
      client: gate.client,
      cache: cache,
      signals: signals.stream,
    );
    final entries = await relaunched.records('u1').fetchAll();
    expect(gate.requests.last.url.queryParameters['since'], 'e.1');
    expect(entries.keys, ['a']);
  });

  test('a reset drops what was cached', () async {
    final answers = [
      page([('a', '1')], cursor: 'e.1', reset: true),
      page([('z', '9')], cursor: 'f.1', reset: true),
    ];
    gate.respond = (_) => (status: 200, body: answers.removeAt(0));
    await cloud.records('u1').fetchAll();
    final entries = await cloud.records('u1').fetchAll();
    expect(entries.keys, ['z']);
  });

  test('a full answer is followed by the next page', () async {
    final answers = [
      page([('a', '1')], cursor: 'e.1', reset: true, more: true),
      page([('b', '2')], cursor: 'e.2'),
    ];
    gate.respond = (_) => (status: 200, body: answers.removeAt(0));
    final entries = await cloud.records('u1').fetchAll();
    expect(entries.keys, unorderedEquals(['a', 'b']));
    expect(gate.requests.last.url.queryParameters['since'], 'e.1');
  });

  test('writes wait for the flush and go out together', () async {
    gate.respond = (request) => request.method == 'GET'
        ? (status: 200, body: page([], cursor: 'e.0', reset: true))
        : (status: 200, body: const {'cursor': 'e.2'});
    final remote = cloud.records('u1');
    await remote.fetchAll();
    await remote.put('a', const RemoteEntry(ciphertext: '1', deleted: false));
    await remote.put('b', const RemoteEntry(ciphertext: '2', deleted: true));
    expect(gate.calls, ['GET /sync/records']);
    await remote.flush();
    expect(gate.calls.last, 'POST /sync/records');
    final sent = (gate.requests.last.body! as Map)['records'] as List;
    expect(sent, hasLength(2));
    expect(cache.copies['u1']!.entries.keys, unorderedEquals(['a', 'b']));
  });

  test('a write that failed is kept for the next flush', () async {
    gate.respond = (_) => (status: 503, body: null);
    final remote = cloud.records('u1');
    await remote.put('a', const RemoteEntry(ciphertext: '1', deleted: false));
    await expectLater(remote.flush(), throwsA(isA<SyncException>()));
    gate.respond = (_) => (status: 200, body: const {'cursor': 'e.1'});
    await remote.flush();
    expect((gate.requests.last.body! as Map)['records'], hasLength(1));
  });

  test(
    'another device\'s change is announced; this one\'s own is not',
    () async {
      gate.respond = (request) => request.method == 'GET'
          ? (status: 200, body: page([], cursor: 'e.1', reset: true))
          : (status: 200, body: const {'cursor': 'e.2'});
      final remote = cloud.records('u1');
      await remote.fetchAll();
      await remote.put('a', const RemoteEntry(ciphertext: '1', deleted: false));
      await remote.flush();
      var fired = 0;
      cloud.watch('u1').listen((_) => fired++);
      signals.add((scope: 'sync', cursor: 'e.1'));
      signals.add((scope: 'sync', cursor: 'e.2'));
      signals.add((scope: 'servers', cursor: null));
      await FakeGate.settle();
      expect(fired, 0);
      signals.add((scope: 'sync', cursor: 'e.3'));
      await FakeGate.settle();
      expect(fired, 1);
    },
  );

  test(
    'no settings read as none, and settings made twice are refused',
    () async {
      gate.respond = (_) => (status: 404, body: const {'error': 'not-found'});
      expect(await cloud.readMeta('u1'), isNull);
      gate.respond = (_) => (status: 409, body: const {'error': 'exists'});
      final meta = SyncMeta(
        salt: Uint8List.fromList([1, 2, 3]),
        iterations: 210000,
        check: 'c',
      );
      expect(await cloud.createMeta('u1', meta), isFalse);
      expect((gate.requests.last.body! as Map)['salt'], 'AQID');
    },
  );

  test('settings read back are the ones made', () async {
    gate.respond = (_) => (
      status: 200,
      body: const {
        'salt': 'AQID',
        'iterations': 210000,
        'check': 'c',
        'epoch': 'e',
      },
    );
    final meta = await cloud.readMeta('u1');
    expect(meta!.salt, [1, 2, 3]);
    expect(meta.iterations, 210000);
  });

  test('an account without Pro stops sync, a busy server does not', () async {
    gate.respond = (_) => (status: 402, body: null);
    await expectLater(
      cloud.records('u1').fetchAll(),
      throwsA(
        isA<SyncException>().having(
          (e) => e.failure,
          'failure',
          SyncFailure.notPro,
        ),
      ),
    );
    gate.respond = (_) => (status: 429, body: null);
    await expectLater(
      cloud.records('u1').fetchAll(),
      throwsA(
        isA<SyncException>().having(
          (e) => e.failure,
          'failure',
          SyncFailure.network,
        ),
      ),
    );
  });

  test('turning sync off everywhere forgets the copy here', () async {
    gate.respond = (_) =>
        (status: 200, body: page([('a', '1')], cursor: 'e.1', reset: true));
    await cloud.records('u1').fetchAll();
    gate.respond = (_) => (status: 200, body: const {'deleted': true});
    await cloud.deleteAll('u1');
    expect(gate.calls.last, 'POST /sync/delete');
    expect(cache.copies, isEmpty);
  });

  test(
    'a write that changed nothing hides no other device\'s change',
    () async {
      gate.respond = (request) => request.method == 'GET'
          ? (status: 200, body: page([], cursor: 'e.4', reset: true))
          : (status: 200, body: const {'cursor': ''});
      final remote = cloud.records('u1');
      await remote.fetchAll();
      await remote.put('a', const RemoteEntry(ciphertext: '1', deleted: false));
      await remote.flush();
      var fired = 0;
      cloud.watch('u1').listen((_) => fired++);
      signals.add((scope: 'sync', cursor: 'e.5'));
      await FakeGate.settle();
      expect(fired, 1);
    },
  );

  test('a disk that refuses the copy does not fail the sync', () async {
    final broken = GateSyncCloud(
      client: gate.client,
      cache: _BrokenCache(),
      signals: signals.stream,
    );
    gate.respond = (_) =>
        (status: 200, body: page([('a', '1')], cursor: 'e.1', reset: true));
    expect((await broken.records('u1').fetchAll()).keys, ['a']);
  });
}
