import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../utils/platform_info.dart';
import '../account/account_service.dart';
import '../analytics/analytics_service.dart';
import '../gate/gate_client.dart';
import '../security/aead.dart';
import '../security/secret_cipher.dart';
import 'gate_sync_cloud.dart';
import 'settings_sync.dart';
import 'storage_sync_local.dart';
import 'sync_crypto.dart';
import 'sync_engine.dart';

/// Where sync stands on this device for the signed-in user.
enum SyncState {
  /// Nobody is signed in, or the build has no accounts.
  signedOut,

  /// The account has no sync yet: a passphrase has to be chosen.
  notSetUp,

  /// The account syncs, and this device has not been given the passphrase.
  locked,

  /// This device holds the key and can sync.
  ready,
}

/// Why setting up, unlocking or syncing did not happen.
enum SyncFailure {
  wrongPassphrase,
  notPro,
  network,
  alreadySetUp,

  /// Sync was turned off for the whole account, from another device.
  turnedOff,

  /// Sync was turned off and on again with another passphrase elsewhere.
  passphraseChanged,
  unknown,
}

class SyncException implements Exception {
  const SyncException(this.failure);

  final SyncFailure failure;

  @override
  String toString() => 'SyncException(${failure.name})';
}

/// The account's sync settings in the cloud: the salt the passphrase is
/// stretched with, and a check sealed with the resulting key.
class SyncMeta {
  const SyncMeta({
    required this.salt,
    required this.iterations,
    required this.check,
  });

  final Uint8List salt;
  final int iterations;
  final String check;
}

/// The cloud, as the service needs it: one account's meta and records.
abstract interface class SyncCloud {
  Future<SyncMeta?> readMeta(String uid);

  /// Writes [meta] unless the account already has one.
  Future<bool> createMeta(String uid, SyncMeta meta);

  SyncRemote records(String uid);

  /// Deletes the account's synced copy and its sync settings, for every
  /// device at once.
  Future<void> deleteAll(String uid);

  /// Fires when another device changes the account's records, so this one
  /// can pull them while it is open. Changes this device is still writing
  /// do not fire.
  Stream<void> watch(String uid);
}

/// Where this device keeps the key once unlocked: the platform keystore.
abstract interface class SyncKeyVault {
  Future<Uint8List?> read(String uid);

  Future<void> write(String uid, Uint8List key);

  Future<void> delete(String uid);
}

/// End-to-end encrypted sync of machines, keys, snippets, groups and pinned
/// host keys between the devices of one account.
///
/// The passphrase never leaves the device. It is stretched into the key on
/// the device, the key is kept in the platform keystore, and the cloud holds
/// only a salt, a check that tells a right passphrase from a wrong one, and
/// records sealed with the key. Forgetting the passphrase loses the cloud
/// copy; the devices keep theirs.
class SyncService {
  SyncService({
    SyncCloud? cloud,
    SyncKeyVault? vault,
    SyncLocal? local,
    String? Function()? uid,
  }) : _cloud = cloud ?? GateSyncCloud(),
       _vault =
           vault ??
           (isLinuxPlatform ? SealedSyncKeyVault() : KeystoreSyncKeyVault()),
       _local = local ?? StorageSyncLocal(),
       _uid = uid ?? (() => AccountService.instance.user?.uid);

  static SyncService get instance => instanceOverride ?? _default;
  static final _default = SyncService();

  /// Stands in for the real service in tests.
  @visibleForTesting
  static SyncService? instanceOverride;

  final SyncCloud _cloud;
  final SyncKeyVault _vault;
  final SyncLocal _local;
  final String? Function() _uid;

  /// When this device last synced, if it has.
  final lastSynced = ValueNotifier<DateTime?>(null);

  /// The account being synced, if anyone is signed in.
  String? get uid => _uid();

  /// Fires when another device changes [uid]'s records.
  Stream<void> watchRemote(String uid) => _cloud.watch(uid);

  Future<SyncState> state() async {
    final uid = _uid();
    if (uid == null) return SyncState.signedOut;
    if (await _vault.read(uid) != null) return SyncState.ready;
    final meta = await _guard(() => _cloud.readMeta(uid));
    return meta == null ? SyncState.notSetUp : SyncState.locked;
  }

  /// Turns sync on for the account with [passphrase], and syncs.
  Future<SyncReport> setUp(String passphrase) async {
    final uid = _requireUid();
    final salt = randomBytes(16);
    final key = await SyncKey.derive(passphrase, salt);
    final created = await _guard(
      () => _cloud.createMeta(
        uid,
        SyncMeta(
          salt: salt,
          iterations: kSyncKdfIterations,
          check: key.sealCheck(uid),
        ),
      ),
    );
    if (!created) throw const SyncException(SyncFailure.alreadySetUp);
    await _vault.write(uid, key.bytes);
    _noteEnabled('new');
    return syncNow();
  }

  /// The kinds of record that are this device's own data, as opposed to
  /// its settings: what [hasLocalData] looks for and [join] can replace.
  static const _dataKinds = {
    'profile',
    'key',
    'snippet',
    'groups',
    'knownHost',
  };

  /// Whether this device holds machines, keys or snippets already - which
  /// joining an account's sync would merge into that account's copy.
  Future<bool> hasLocalData() async => (await _local.readAll()).any(
    (record) => const {'profile', 'key', 'snippet'}.contains(record.kind),
  );

  /// The key [passphrase] stands for, once it has opened the account's copy.
  /// Changes nothing on this device: a typo is found before anything is asked
  /// or decided about the data.
  Future<SyncKey> checkPassphrase(String passphrase) async {
    final uid = _requireUid();
    final meta = await _guard(() => _cloud.readMeta(uid));
    if (meta == null) throw const SyncException(SyncFailure.unknown);
    final key = await SyncKey.derive(
      passphrase,
      meta.salt,
      iterations: meta.iterations,
    );
    if (!key.opensCheck(uid, meta.check)) {
      throw const SyncException(SyncFailure.wrongPassphrase);
    }
    return key;
  }

  /// Gives this device the passphrase of an account that already syncs,
  /// and syncs; see [join].
  Future<SyncReport> unlock(String passphrase) async =>
      join(await checkPassphrase(passphrase));

  /// Joins an account that already syncs with the [key] its passphrase gave,
  /// and syncs. With [replaceLocal], what the device held before - another
  /// account's machines, say - is deleted first and the account's copy
  /// taken as it is, instead of the two being merged; only once the copy
  /// has been read, so a network failure deletes nothing.
  Future<SyncReport> join(SyncKey key, {bool replaceLocal = false}) async {
    final uid = _requireUid();
    await _vault.write(uid, key.bytes);
    if (replaceLocal) await _replaceLocal(uid);
    _noteEnabled('joined');
    return syncNow();
  }

  Future<void> _replaceLocal(String uid) async {
    await _guard(() => _cloud.records(uid).fetchAll());
    for (final record in await _local.readAll()) {
      if (_dataKinds.contains(record.kind)) {
        await _local.delete(record.kind, record.id);
      }
    }
    await PreferencesSyncBase(uid).write(const {});
  }

  /// Records sync coming on for this device: [outcome] is `new` for an
  /// account that starts syncing, `joined` for one more device of one that
  /// already does.
  void _noteEnabled(String outcome) => unawaited(
    AnalyticsService.instance.capture(
      AnalyticsEvent.syncEnabled,
      properties: {AnalyticsProperty.outcome: outcome},
    ),
  );

  /// Syncs, after checking the account still syncs under this device's key:
  /// one small read, which is what stops a device that missed sync being
  /// turned off from quietly uploading everything again under a key nobody
  /// has any more.
  Future<SyncReport> syncNow() async {
    final uid = _requireUid();
    final bytes = await _vault.read(uid);
    if (bytes == null) throw const SyncException(SyncFailure.unknown);
    final meta = await _guard(() => _cloud.readMeta(uid));
    if (meta == null || !SyncKey(bytes).opensCheck(uid, meta.check)) {
      await forgetOnThisDevice();
      throw SyncException(
        meta == null ? SyncFailure.turnedOff : SyncFailure.passphraseChanged,
      );
    }
    final report = await _guard(
      () => SyncEngine(
        key: SyncKey(bytes),
        uid: uid,
        remote: _cloud.records(uid),
        local: _local,
        base: PreferencesSyncBase(uid),
      ).run(),
    );
    lastSynced.value = DateTime.now();
    return report;
  }

  /// Turns sync off for the whole account: the synced copy is deleted and
  /// every device forgets its key on its next sync. Data on the devices is
  /// not touched. Works without Pro.
  Future<void> deleteEverywhere() async {
    final uid = _requireUid();
    await _guard(() => _cloud.deleteAll(uid));
    await forgetOnThisDevice();
  }

  /// Stops syncing on this device: forgets the key and what was agreed.
  /// The cloud copy and the other devices are left as they are.
  Future<void> forgetOnThisDevice() async {
    final uid = _uid();
    if (uid == null) return;
    await _vault.delete(uid);
    await PreferencesSyncBase(uid).write(const {});
    await SettingsSync.forgetTimes();
    lastSynced.value = null;
  }

  String _requireUid() {
    final uid = _uid();
    if (uid == null) throw const SyncException(SyncFailure.unknown);
    return uid;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on SyncException {
      rethrow;
    } on GateException catch (error) {
      throw SyncException(switch (error.failure) {
        GateFailure.notPro => SyncFailure.notPro,
        GateFailure.invalid || GateFailure.overQuota => SyncFailure.unknown,
        _ => SyncFailure.network,
      });
    }
  }
}

/// The base of the three-way merge, per account, in shared preferences:
/// only hashes of what was agreed, nothing of the records themselves.
class PreferencesSyncBase implements SyncBaseStore {
  PreferencesSyncBase(this.uid);

  final String uid;

  String get _key => 'sync_base_$uid';

  @override
  Future<Map<String, String>> read() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as Map).cast<String, String>();
    } catch (_) {
      return {};
    }
  }

  @override
  Future<void> write(Map<String, String> hashes) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_key, jsonEncode(hashes));
  }
}

class KeystoreSyncKeyVault implements SyncKeyVault {
  KeystoreSyncKeyVault([
    this._storage = const FlutterSecureStorage(
      iOptions: kMasterKeyIOSOptions,
      mOptions: kMasterKeyMacOSOptions,
    ),
  ]);

  final FlutterSecureStorage _storage;

  String _entry(String uid) => 'sync_key_$uid';

  @override
  Future<Uint8List?> read(String uid) async {
    final raw = await _storage.read(key: _entry(uid));
    return raw == null ? null : base64Decode(raw);
  }

  @override
  Future<void> write(String uid, Uint8List key) =>
      _storage.write(key: _entry(uid), value: base64Encode(key));

  @override
  Future<void> delete(String uid) => _storage.delete(key: _entry(uid));
}

/// The sync key sealed with the app's master key in shared preferences,
/// for Linux: a desktop session may have no keyring, and the master key
/// already falls back to a private file there ([SecretCipher]), where the
/// keyring alone would leave sync unable to remember its key.
class SealedSyncKeyVault implements SyncKeyVault {
  SealedSyncKeyVault({SecretCipher? cipher})
    : _cipher = cipher ?? SecretCipher.instance;

  final SecretCipher _cipher;

  String _entry(String uid) => 'sync_key_sealed_$uid';

  @override
  Future<Uint8List?> read(String uid) async {
    final stored = (await SharedPreferences.getInstance()).getString(
      _entry(uid),
    );
    if (stored == null) return null;
    final opened = await _cipher.open(stored, aad: _entry(uid));
    return opened == null ? null : base64Decode(opened);
  }

  @override
  Future<void> write(String uid, Uint8List key) async {
    await (await SharedPreferences.getInstance()).setString(
      _entry(uid),
      await _cipher.seal(base64Encode(key), aad: _entry(uid)),
    );
  }

  @override
  Future<void> delete(String uid) async =>
      (await SharedPreferences.getInstance()).remove(_entry(uid));
}
