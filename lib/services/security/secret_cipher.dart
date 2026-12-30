import 'dart:convert';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../utils/platform_info.dart';
import 'aead.dart';
import 'file_fallback_master_key_store.dart';

const _masterKeyEntry = 'termphin_master_key_v1';

/// How the master key is held in the iOS keychain.
///
/// `first_unlock_this_device` rather than the package's default of `unlocked`,
/// for the half of that name that is not about locking: a `ThisDeviceOnly`
/// item is left out of backups and out of a device-to-device transfer, so the
/// key that decrypts every stored password and private key cannot arrive on
/// hardware the user was not holding when they typed them. `first_unlock` over
/// `unlocked` because the key is read on the way into a connection, which a
/// screen that locked mid-transfer must not fail.
///
/// Changing this later is not free: an existing keychain item keeps the
/// accessibility it was written with, so a change needs the entry deleted and
/// rewritten, which on a device that has one means losing every sealed secret.
/// It is set now, before the iOS build ships, because that is when nobody has
/// one yet.
///
/// `synchronizable` is already false by default, which is what keeps this out
/// of iCloud Keychain; it is named here so a future edit has to decide about
/// it deliberately.
const kMasterKeyIOSOptions = IOSOptions(
  accessibility: KeychainAccessibility.first_unlock_this_device,
  synchronizable: false,
);

/// The master key's keychain on a Mac: the login keychain, not the data
/// protection one.
///
/// The data protection keychain answers -34018 ("a required entitlement
/// isn't present") to an app without a keychain access group, which takes a
/// provisioning profile and a team - a build signed only to run locally has
/// neither, and every import or saved password failed on it. The login
/// keychain needs no entitlement and still keeps the key to this user on
/// this Mac. Like the iOS options, it is set before the macOS build ships:
/// switching later would strand the key in the keychain it was written to.
const kMasterKeyMacOSOptions = MacOsOptions(
  usesDataProtectionKeychain: false,
  synchronizable: false,
);

/// The keychain holds the master key but did not hand it over: the user turned
/// a Mac's password prompt down, or an iPhone was not unlocked since it
/// started.
///
/// Not the same as a missing key. Everything sealed is still readable once the
/// keychain answers, so nothing may be written in its place meanwhile.
class MasterKeyRefused implements Exception {
  const MasterKeyRefused(this.reason);

  final String reason;

  @override
  String toString() => 'The keychain did not hand over the key: $reason';
}

/// Where the master key lives. Abstracted so tests can supply an in-memory
/// double rather than driving the Android Keystore over a platform channel.
abstract class MasterKeyStore {
  Future<String?> read();
  Future<void> write(String value);
}

class KeystoreMasterKeyStore implements MasterKeyStore {
  const KeystoreMasterKeyStore([
    this._storage = const FlutterSecureStorage(
      iOptions: kMasterKeyIOSOptions,
      mOptions: kMasterKeyMacOSOptions,
    ),
  ]);

  final FlutterSecureStorage _storage;

  /// Apple's keychain says when an entry does not exist, which reads as null,
  /// so any error there is a refusal. The other platforms fail the same way
  /// for a key that is gone for good, and theirs stays an ordinary error.
  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _masterKeyEntry);
    } on PlatformException catch (error) {
      if (!isIOSPlatform && !isMacOSPlatform) rethrow;
      throw MasterKeyRefused('${error.message} (${error.details})');
    }
  }

  @override
  Future<void> write(String value) =>
      _storage.write(key: _masterKeyEntry, value: value);
}

/// Seals the credentials that [ProfileStorage] and [SshKeyStorage] persist.
///
/// One random 256-bit master key encrypts every secret; only the master key
/// itself is held by the platform keystore. Storing each secret in the
/// keystore directly would be simpler, but keystore material is device-bound
/// and cannot be exported, so a layout built on it could never leave the
/// device.
class SecretCipher {
  SecretCipher({MasterKeyStore? store, Random? random})
    : _store = store ?? _platformStore(),
      _random = random;

  /// A Linux session may have no keyring at all; there the key falls back to
  /// a private file rather than failing to seal anything.
  static MasterKeyStore _platformStore() => isLinuxPlatform
      ? FileFallbackMasterKeyStore()
      : const KeystoreMasterKeyStore();

  static final SecretCipher instance = SecretCipher();

  final MasterKeyStore _store;
  final Random? _random;

  Uint8List? _masterKey;

  /// Held only while the first load is in flight, so two concurrent callers
  /// cannot each generate a master key and have one silently win. Dropped once
  /// resolved: a future outlives the zone it was created in, and awaiting a
  /// stale one never resumes.
  Future<Uint8List>? _loadingMasterKey;

  /// How long a refusal stands before the keychain is asked again. A list of
  /// machines opens one secret after another, and each would bring the same
  /// password prompt back.
  static const _refusalStands = Duration(seconds: 30);

  (MasterKeyRefused, DateTime)? _refused;

  /// Sealed values that did not open in this run, see [keepUnopened].
  final Set<String> _unopened = {};

  bool isSealed(String value) => value.startsWith(sealPrefix);

  /// Throws [MasterKeyRefused] while the keychain keeps the key to itself.
  Future<Uint8List> masterKey() async {
    final cached = _masterKey;
    if (cached != null) return cached;
    if (_refused case (
      final refusal,
      final at,
    ) when clock.now().difference(at) < _refusalStands) {
      throw refusal;
    }
    try {
      return _masterKey = await (_loadingMasterKey ??= _loadOrCreateKey());
    } on MasterKeyRefused catch (refusal) {
      _refused = (refusal, clock.now());
      rethrow;
    } finally {
      _loadingMasterKey = null;
    }
  }

  Future<String> seal(String plaintext, {required String aad}) async =>
      sealBytes(
        await masterKey(),
        utf8Bytes(plaintext),
        aad: aad,
        random: _random,
      );

  /// Returns [value] unchanged when it predates encryption, so callers can
  /// hand over whatever is on disk.
  ///
  /// Null means the value could not be opened: either the master key is gone
  /// (keystore entries do not survive a device transfer, and some vendors drop
  /// them when the screen lock changes) or the record was tampered with.
  /// Callers keep the surrounding record and ask the user for the secret
  /// again rather than treating the whole entry as lost.
  ///
  /// Throws [MasterKeyRefused] when the value may well open later.
  Future<String?> open(String value, {required String aad}) async {
    if (!isSealed(value)) return value;
    final opened = openBytes(await masterKey(), value, aad: aad);
    if (opened == null) return null;
    try {
      return utf8.decode(opened);
    } catch (_) {
      return null;
    }
  }

  /// [open] for one secret of a listed record: null also when the key was
  /// refused, so the record is listed without its secret. Remembers what did
  /// not open for [keepUnopened].
  Future<String?> openListed(String value, {required String aad}) async {
    String? opened;
    try {
      opened = await open(value, aad: aad);
    } on MasterKeyRefused {
      opened = null;
    }
    if (opened == null) _unopened.add(value);
    return opened;
  }

  /// What to store for a secret that is blank in a record being saved: [stored]
  /// when it never opened in this run, so the record was read without it, and
  /// [blank] otherwise, when the user cleared it.
  Object? keepUnopened(Object? stored, {required Object? blank}) =>
      _unopened.contains(stored) ? stored : blank;

  /// Reads the stored master key, or generates and stores a fresh one.
  ///
  /// Outside Apple's keychain a keystore that cannot be read is
  /// indistinguishable from a missing key: either way the old ciphertext is
  /// unrecoverable, and refusing to start would strand the user with an app
  /// that never works again. [MasterKeyRefused] is the case where it is not,
  /// and a fresh key would destroy the good one.
  Future<Uint8List> _loadOrCreateKey() async {
    try {
      final stored = await _store.read();
      if (stored != null) {
        final decoded = base64Decode(stored);
        if (decoded.length == 32) return decoded;
      }
    } on MasterKeyRefused {
      rethrow;
    } catch (error) {
      debugPrint('[SecretCipher] Unable to read the master key: $error');
    }
    final fresh = randomBytes(32, _random);
    await _store.write(base64Encode(fresh));
    return fresh;
  }
}
