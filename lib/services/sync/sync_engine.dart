import 'package:clock/clock.dart';

import 'sync_crypto.dart';

/// The kinds every app with sync knows. A record of any other kind is sealed
/// so that those apps cannot open it ([SyncKey.seal]'s `hidden`): one that
/// could would pull it, have nowhere to keep it, and on its next sync take
/// its absence for a deletion.
const kSyncKindsEveryAppKnows = {
  'profile',
  'key',
  'snippet',
  'groups',
  'knownHost',
  'presenceKey',
  'setting',
};

/// One synced thing, in the clear, as both sides of a sync see it.
class SyncRecord {
  const SyncRecord({
    required this.kind,
    required this.id,
    required this.data,
    required this.updatedAt,
    this.missingSecrets = false,
  });

  /// `profile`, `key`, `snippet`, `groups`, `knownHost`, `presenceKey`,
  /// `setting`, `password`, `certificate`, `tunnel`.
  final String kind;
  final String id;
  final Map<String, Object?> data;

  /// When it last changed, by the clock of the device that changed it. Only
  /// settles a conflict, where both sides changed it since the last sync.
  final DateTime updatedAt;

  /// Whether [data] lacks a secret this device holds but can no longer open.
  /// Such a record is never sent; the account's copy replaces it.
  final bool missingSecrets;

  String get hash => contentHash(data);
}

/// What the store holds for a record: its sealed payload, or that it was
/// deleted.
class RemoteEntry {
  const RemoteEntry({required this.ciphertext, required this.deleted});

  final String ciphertext;
  final bool deleted;
}

/// The cloud side, as encrypted documents keyed by [SyncKey.documentId].
abstract interface class SyncRemote {
  Future<Map<String, RemoteEntry>> fetchAll();

  /// Writes [entry], now or at the next [flush].
  Future<void> put(String documentId, RemoteEntry entry);

  /// Sends whatever [put] still holds. The engine calls it before it
  /// records what both sides agree on, so a write that never arrived is
  /// made again on the next sync rather than taken as done.
  Future<void> flush();
}

/// This device's side: what it holds, and the ways to change it.
abstract interface class SyncLocal {
  Future<List<SyncRecord>> readAll();

  /// Whether this device keeps records of [kind]. One it does not - written
  /// by a newer version of the app - is left alone in the store: never
  /// pulled, never agreed on, so never taken for a deletion here.
  bool stores(String kind);

  Future<void> upsert(SyncRecord record);

  Future<void> delete(String kind, String id);
}

/// What the device remembers between syncs: the hash each record had when it
/// last agreed with the store. That is what tells "I changed it" from "the
/// other device changed it" from "both did".
///
/// A record this device stores differently than it pulled it - a setting
/// whose list it fills in with choices the sender's version did not have, or
/// clears of ones this version does not know - is remembered under both
/// hashes: the pulled one under its document id, the stored one under
/// [storedFormPrefix] and the id. Either one is the agreed state. Without
/// the second, the stored form reads as a change made here and goes back to
/// the account, where the other version turns it back, for ever. The second
/// sits under a key of its own so an app from before it, put back on the
/// device, finds exactly the state it would have kept itself: it skips the
/// key, which matches no document, and drops it on its next write.
abstract interface class SyncBaseStore {
  /// Marks the key of a record's stored-form hash in the map.
  static const storedFormPrefix = '~';

  Future<Map<String, String>> read();

  Future<void> write(Map<String, String> hashes);
}

/// What a sync did, for the screen to report.
class SyncReport {
  const SyncReport({
    this.pulled = 0,
    this.pushed = 0,
    this.deletedHere = 0,
    this.deletedThere = 0,
    this.unreadable = 0,
  });

  final int pulled;
  final int pushed;
  final int deletedHere;
  final int deletedThere;

  /// Documents this key could not open: sealed with another passphrase, or
  /// damaged. Left alone.
  final int unreadable;
}

/// Two-way sync of [SyncRecord]s, end-to-end encrypted.
///
/// A three-way merge against the last agreed state ([SyncBaseStore]): a
/// record only one side changed takes that side; one both changed takes the
/// newer `updatedAt`, and on a tie the account's copy - a device joining
/// sync, whose untouched settings carry no time, adopts the account's
/// rather than overwriting them with its defaults; one a side deleted is
/// deleted on the other unless the
/// other changed it meanwhile, which brings it back. A deletion is kept in
/// the store as a tombstone so a device that has been away learns of it. A
/// record this device lost the secrets of ([SyncRecord.missingSecrets]) takes
/// the account's copy, whatever the times say.
class SyncEngine {
  SyncEngine({
    required this.key,
    required this.uid,
    required this.remote,
    required this.local,
    required this.base,
  });

  final SyncKey key;
  final String uid;
  final SyncRemote remote;
  final SyncLocal local;
  final SyncBaseStore base;

  Future<SyncReport> run() async {
    final remoteEntries = await remote.fetchAll();
    final localRecords = {
      for (final record in await local.readAll())
        key.documentId(record.kind, record.id): record,
    };
    final agreed = await base.read();
    final next = <String, String>{};

    var pulled = 0;
    var pushed = 0;
    var deletedHere = 0;
    var deletedThere = 0;
    var unreadable = 0;

    final remoteRecords = <String, SyncRecord?>{};
    final ownedRemote = <String>{};
    for (final MapEntry(key: documentId, value: entry)
        in remoteEntries.entries) {
      final payload = key.open(
        entry.ciphertext,
        uid: uid,
        documentId: documentId,
      );
      if (payload == null) {
        unreadable++;
        continue;
      }
      ownedRemote.add(documentId);
      remoteRecords[documentId] = entry.deleted ? null : _fromPayload(payload);
    }

    Future<void> push(String documentId, SyncRecord record) async {
      await remote.put(
        documentId,
        RemoteEntry(
          ciphertext: key.seal(
            _toPayload(record),
            uid: uid,
            documentId: documentId,
            hidden: !kSyncKindsEveryAppKnows.contains(record.kind),
          ),
          deleted: false,
        ),
      );
      next[documentId] = record.hash;
      pushed++;
    }

    Future<void> tombstone(String documentId, SyncRecord gone) async {
      await remote.put(
        documentId,
        RemoteEntry(
          ciphertext: key.seal(
            {'kind': gone.kind, 'id': gone.id},
            uid: uid,
            documentId: documentId,
            hidden: !kSyncKindsEveryAppKnows.contains(gone.kind),
          ),
          deleted: true,
        ),
      );
      deletedThere++;
    }

    final pulledHashes = <String, String>{};
    Future<void> pull(String documentId, SyncRecord record) async {
      await local.upsert(record);
      next[documentId] = record.hash;
      pulledHashes[documentId] = record.hash;
      pulled++;
    }

    final ids = {
      ...localRecords.keys,
      ...ownedRemote,
      for (final id in agreed.keys)
        if (!id.startsWith(SyncBaseStore.storedFormPrefix)) id,
    };
    for (final documentId in ids) {
      final mine = localRecords[documentId];
      final theirs = remoteRecords[documentId];
      final known = ownedRemote.contains(documentId);
      final last = agreed[documentId];
      final storedForm = agreed['${SyncBaseStore.storedFormPrefix}$documentId'];
      final lastHashes = {?last, ?storedForm};

      if (mine == null && !known) continue;
      if (mine == null && theirs != null && !local.stores(theirs.kind)) {
        continue;
      }

      if (mine != null && mine.missingSecrets) {
        if (theirs != null) {
          await pull(documentId, theirs);
        } else if (last != null) {
          next[documentId] = last;
        }
        continue;
      }

      if (mine != null && !known) {
        await push(documentId, mine);
        continue;
      }

      if (mine == null) {
        if (theirs == null) continue;
        if (!lastHashes.contains(theirs.hash)) {
          await pull(documentId, theirs);
        } else {
          await tombstone(documentId, theirs);
        }
        continue;
      }

      if (theirs == null) {
        if (lastHashes.contains(mine.hash)) {
          await local.delete(mine.kind, mine.id);
          deletedHere++;
        } else {
          await push(documentId, mine);
        }
        continue;
      }

      if (mine.hash == theirs.hash) {
        next[documentId] = mine.hash;
        continue;
      }
      final iChanged = !lastHashes.contains(mine.hash);
      final theyChanged = !lastHashes.contains(theirs.hash);
      if (!iChanged && !theyChanged) {
        next[documentId] = last!;
        if (storedForm != null) {
          next['${SyncBaseStore.storedFormPrefix}$documentId'] = storedForm;
        }
        continue;
      }
      final takeTheirs =
          !iChanged ||
          (theyChanged && !theirs.updatedAt.isBefore(mine.updatedAt));
      if (takeTheirs) {
        await pull(documentId, theirs);
      } else {
        await push(documentId, mine);
      }
    }

    if (pulledHashes.isNotEmpty) {
      for (final record in await local.readAll()) {
        final documentId = key.documentId(record.kind, record.id);
        final came = pulledHashes[documentId];
        if (came != null && came != record.hash) {
          next['${SyncBaseStore.storedFormPrefix}$documentId'] = record.hash;
        }
      }
    }

    await remote.flush();
    await base.write(next);
    return SyncReport(
      pulled: pulled,
      pushed: pushed,
      deletedHere: deletedHere,
      deletedThere: deletedThere,
      unreadable: unreadable,
    );
  }

  static Map<String, Object?> _toPayload(SyncRecord record) => {
    'kind': record.kind,
    'id': record.id,
    'updatedAt': record.updatedAt.toUtc().toIso8601String(),
    'data': record.data,
  };

  static SyncRecord? _fromPayload(Map<String, Object?> payload) {
    final kind = payload['kind'];
    final id = payload['id'];
    final data = payload['data'];
    if (kind is! String || id is! String || data is! Map) return null;
    return SyncRecord(
      kind: kind,
      id: id,
      data: data.cast<String, Object?>(),
      updatedAt:
          DateTime.tryParse('${payload['updatedAt']}') ?? clock.now().toUtc(),
    );
  }
}
