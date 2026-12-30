import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/saved_password.dart';
import '../security/secret_cipher.dart';
import 'profile_storage.dart';
import 'stored_records.dart';
import 'write_queue.dart';

const _kSavedPasswordsPrefsKey = 'saved_passwords_v1';

/// The only field worth sealing - the name and the machines stay readable so
/// the list can show them without touching the keystore.
const _secretField = 'secret';

class PasswordStorage {
  PasswordStorage({SecretCipher? cipher})
    : _cipher = cipher ?? SecretCipher.instance;

  final SecretCipher _cipher;

  /// See [ProfileStorage] - shared across instances because the thing being
  /// serialised is the SharedPreferences key, not the object holding it.
  static final WriteQueue _writes = WriteQueue();

  /// Loads saved passwords, resealing any entry written before encryption
  /// shipped - that migration needs no separate step, since it happens on
  /// the first read.
  Future<List<SavedPassword>> loadPasswords() async {
    final (passwords, sawPlaintext) = await _read();
    if (sawPlaintext) await savePasswords(passwords);
    return passwords;
  }

  /// Decodes what is on disk. Kept separate from [loadPasswords] so
  /// [savePasswords] can look at the stored records without re-entering the
  /// migration that calls it.
  ///
  /// An entry that fails to decode is skipped, so the rest stay available.
  Future<(List<SavedPassword>, bool)> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(_kSavedPasswordsPrefsKey) ?? [];
    final passwords = <SavedPassword>[];
    var sawPlaintext = false;
    for (final rawPassword in rawList) {
      try {
        final json = jsonDecode(rawPassword) as Map<String, dynamic>;
        final id = json['id'] as String;
        final secret = json[_secretField] as String?;
        if (secret != null) {
          if (!_cipher.isSealed(secret)) sawPlaintext = true;
          json[_secretField] =
              await _cipher.openListed(secret, aad: '$id/$_secretField') ?? '';
        }
        passwords.add(SavedPassword.fromJson(json));
      } catch (_) {}
    }
    return (passwords, sawPlaintext);
  }

  /// See [ProfileStorage.saveProfiles] for a secret that did not open.
  Future<void> savePasswords(List<SavedPassword> passwords) async {
    final prefs = await SharedPreferences.getInstance();
    final stored = storedRecordsById(
      prefs.getStringList(_kSavedPasswordsPrefsKey),
    );

    final encoded = <String>[];
    for (final password in passwords) {
      final json = password.toJson();
      final unopened = password.secret.isEmpty
          ? _cipher.keepUnopened(
              stored[password.id]?[_secretField],
              blank: null,
            )
          : null;
      json[_secretField] =
          unopened ??
          await _cipher.seal(
            password.secret,
            aad: '${password.id}/$_secretField',
          );
      encoded.add(jsonEncode(json));
    }
    await prefs.setStringList(_kSavedPasswordsPrefsKey, encoded);
  }

  /// See [recordsMissingSecrets].
  Future<Set<String>> missingSecrets() async => recordsMissingSecrets(
    (await SharedPreferences.getInstance()).getStringList(
      _kSavedPasswordsPrefsKey,
    ),
    _cipher,
    fields: const [_secretField],
  );

  /// See [withoutMissingSecrets].
  Future<void> clearMissingSecrets(String id) => _writes.run(() async {
    final preferences = await SharedPreferences.getInstance();
    final cleaned = await withoutMissingSecrets(
      preferences.getStringList(_kSavedPasswordsPrefsKey),
      _cipher,
      id: id,
      fields: const [_secretField],
    );
    await preferences.setStringList(_kSavedPasswordsPrefsKey, cleaned);
  });

  Future<void> addPassword(SavedPassword password) => _writes.run(() async {
    final passwords = await loadPasswords();
    passwords.add(password);
    await savePasswords(passwords);
  });

  Future<void> updatePassword(SavedPassword password) => _writes.run(() async {
    final passwords = await loadPasswords();
    final index = passwords.indexWhere((p) => p.id == password.id);
    if (index == -1) {
      throw StateError('Saved password not found.');
    }
    passwords[index] = password;
    await savePasswords(passwords);
  });

  Future<void> deletePassword(String id) => _writes.run(() async {
    final passwords = await loadPasswords();
    passwords.removeWhere((password) => password.id == id);
    await savePasswords(passwords);
  });

  Future<SavedPassword?> getPassword(String id) async {
    final passwords = await loadPasswords();
    try {
      return passwords.firstWhere((password) => password.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Drops a deleted machine from every password's default list. The
  /// passwords keep their own updatedAt: this is housekeeping on this device,
  /// not an edit the user made.
  Future<void> forgetProfile(String profileId) => _writes.run(() async {
    final passwords = await loadPasswords();
    if (!passwords.any((password) => password.profileIds.contains(profileId))) {
      return;
    }
    final forgotten = [
      for (final password in passwords)
        password.profileIds.contains(profileId)
            ? password.copyWith(
                profileIds: [
                  for (final id in password.profileIds)
                    if (id != profileId) id,
                ],
              )
            : password,
    ];
    await savePasswords(forgotten);
  });
}
