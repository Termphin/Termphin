import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../gate/gate_client.dart';
import 'sync_engine.dart';
import 'sync_service.dart';

/// What this device last read of the account's synced copy: every record as
/// the server holds it, and the cursor to ask from next time. A sync then
/// asks only for what changed since, and the server answers an unchanged
/// copy with nothing.
class GateRecordCache {
  GateRecordCache({required this.cursor, required this.entries});

  GateRecordCache.empty() : cursor = '', entries = {};

  String cursor;
  final Map<String, RemoteEntry> entries;

  Map<String, Object?> toJson() => {
    'cursor': cursor,
    'entries': {
      for (final MapEntry(:key, :value) in entries.entries)
        key: {'c': value.ciphertext, 'd': value.deleted},
    },
  };

  static GateRecordCache fromJson(Object? json) {
    if (json is! Map) return GateRecordCache.empty();
    final cursor = json['cursor'];
    final entries = json['entries'];
    return GateRecordCache(
      cursor: cursor is String ? cursor : '',
      entries: {
        if (entries is Map)
          for (final MapEntry(:key, :value) in entries.entries)
            if (key is String && value is Map && value['c'] is String)
              key: RemoteEntry(
                ciphertext: value['c'] as String,
                deleted: value['d'] == true,
              ),
      },
    );
  }
}

/// Where [GateRecordCache]s are kept between launches.
abstract interface class GateCacheStore {
  Future<GateRecordCache> read(String uid);

  Future<void> write(String uid, GateRecordCache cache);

  Future<void> delete(String uid);
}

/// One file per account in the app's support directory. The records in it
/// are sealed with the sync key, as on the server.
class FileGateCacheStore implements GateCacheStore {
  FileGateCacheStore({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directory;

  Future<File> _file(String uid) async {
    final safe = base64Url.encode(utf8.encode(uid)).replaceAll('=', '');
    return File('${(await _directory()).path}/sync_copy_$safe.json');
  }

  @override
  Future<GateRecordCache> read(String uid) async {
    try {
      final file = await _file(uid);
      if (!await file.exists()) return GateRecordCache.empty();
      return GateRecordCache.fromJson(jsonDecode(await file.readAsString()));
    } on Object {
      return GateRecordCache.empty();
    }
  }

  @override
  Future<void> write(String uid, GateRecordCache cache) async {
    final file = await _file(uid);
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(jsonEncode(cache.toJson()), flush: true);
    await temporary.rename(file.path);
  }

  @override
  Future<void> delete(String uid) async {
    final file = await _file(uid);
    if (await file.exists()) await file.delete();
  }
}

/// The account's sync settings and records on Termphin's server.
///
/// A device keeps the copy it last read ([GateRecordCache]) and asks only
/// for what came after it, so syncing an unchanged account costs one small
/// request. Another device's change is announced over the live status
/// connection ([GateSignals]); nothing polls.
class GateSyncCloud implements SyncCloud {
  GateSyncCloud({
    GateClient? client,
    GateCacheStore? cache,
    Stream<GateChange>? signals,
  }) : _client = client ?? GateClient.instance,
       _cache = cache ?? FileGateCacheStore(),
       _signals = signals ?? GateSignals.instance.changes;

  final GateClient _client;
  final GateCacheStore _cache;
  final Stream<GateChange> _signals;

  final _loaded = <String, GateRecordCache>{};

  /// The cursors this device's own writes produced, which the server
  /// announces like anyone's.
  final _own = <String>{};

  Future<GateRecordCache> _copy(String uid) async =>
      _loaded[uid] ??= await _cache.read(uid);

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on GateException catch (error) {
      throw SyncException(switch (error.failure) {
        GateFailure.notPro => SyncFailure.notPro,
        GateFailure.invalid || GateFailure.overQuota => SyncFailure.unknown,
        _ => SyncFailure.network,
      });
    }
  }

  @override
  Future<SyncMeta?> readMeta(String uid) => _guard(() async {
    try {
      final body = await _client.call('GET', '/sync/meta');
      if (body is! Map) throw const SyncException(SyncFailure.network);
      final salt = body['salt'];
      final iterations = body['iterations'];
      final check = body['check'];
      if (salt is! String || iterations is! int || check is! String) {
        throw const SyncException(SyncFailure.network);
      }
      return SyncMeta(
        salt: base64Decode(salt),
        iterations: iterations,
        check: check,
      );
    } on GateException catch (error) {
      if (error.failure == GateFailure.notFound) return null;
      rethrow;
    }
  });

  @override
  Future<bool> createMeta(String uid, SyncMeta meta) => _guard(() async {
    try {
      await _client.call(
        'POST',
        '/sync/meta',
        body: {
          'salt': base64Encode(meta.salt),
          'iterations': meta.iterations,
          'check': meta.check,
        },
      );
      return true;
    } on GateException catch (error) {
      if (error.failure == GateFailure.exists) return false;
      rethrow;
    }
  });

  @override
  SyncRemote records(String uid) => _GateRecords(this, uid);

  /// Through the server, which deletes the copy for every device at once;
  /// works without Pro.
  @override
  Future<void> deleteAll(String uid) => _guard(() async {
    await _client.call('POST', '/sync/delete');
    _loaded.remove(uid);
    await _cache.delete(uid);
  });

  @override
  Stream<void> watch(String uid) => _signals
      .where(
        (change) =>
            change.scope == GateScope.sync &&
            change.cursor != _loaded[uid]?.cursor &&
            !_own.contains(change.cursor),
      )
      .map((_) {});

  /// Saves [copy] for the next launch. A disk that refuses it costs only a
  /// full read after a relaunch: the copy in memory still serves this one.
  Future<void> _keep(String uid, GateRecordCache copy) async {
    try {
      await _cache.write(uid, copy);
    } on Object {
      return;
    }
  }

  Future<Map<String, RemoteEntry>> _fetchAll(String uid) => _guard(() async {
    final copy = await _copy(uid);
    final entries = Map.of(copy.entries);
    var cursor = copy.cursor;
    for (var page = 0; page < 1000; page++) {
      final body = await _client.call(
        'GET',
        '/sync/records',
        query: {'since': cursor},
      );
      if (body is! Map) throw const SyncException(SyncFailure.network);
      if (body['reset'] == true) entries.clear();
      final records = body['records'];
      if (records is List) {
        for (final record in records) {
          if (record is! Map) continue;
          final id = record['id'];
          final ciphertext = record['ciphertext'];
          if (id is! String || ciphertext is! String) continue;
          entries[id] = RemoteEntry(
            ciphertext: ciphertext,
            deleted: record['deleted'] == true,
          );
        }
      }
      final next = body['cursor'];
      if (next is String) cursor = next;
      if (body['more'] != true) break;
    }
    final updated = GateRecordCache(cursor: cursor, entries: entries);
    _loaded[uid] = updated;
    await _keep(uid, updated);
    return Map.of(entries);
  });

  Future<void> _write(String uid, Map<String, RemoteEntry> pending) =>
      _guard(() async {
        final items = pending.entries.toList();
        for (var start = 0; start < items.length; start += 200) {
          final chunk = items.sublist(
            start,
            start + 200 > items.length ? items.length : start + 200,
          );
          final body = await _client.call(
            'POST',
            '/sync/records',
            body: {
              'records': [
                for (final MapEntry(:key, :value) in chunk)
                  {
                    'id': key,
                    'ciphertext': value.ciphertext,
                    'deleted': value.deleted,
                  },
              ],
            },
          );
          final cursor = body is Map ? body['cursor'] : null;
          if (cursor is String && cursor.isNotEmpty) _own.add(cursor);
        }
        final copy = await _copy(uid);
        copy.entries.addAll(pending);
        await _keep(uid, copy);
      });
}

class _GateRecords implements SyncRemote {
  _GateRecords(this._cloud, this._uid);

  final GateSyncCloud _cloud;
  final String _uid;
  final _pending = <String, RemoteEntry>{};

  @override
  Future<Map<String, RemoteEntry>> fetchAll() => _cloud._fetchAll(_uid);

  /// Held until [flush], which sends them all at once.
  @override
  Future<void> put(String documentId, RemoteEntry entry) async {
    _pending[documentId] = entry;
  }

  @override
  Future<void> flush() async {
    if (_pending.isEmpty) return;
    final sending = Map.of(_pending);
    await _cloud._write(_uid, sending);
    for (final id in sending.keys) {
      _pending.remove(id);
    }
  }
}
