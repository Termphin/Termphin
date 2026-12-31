import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/port_forwarding_rule.dart';
import '../../models/ssh_profile.dart';
import '../security/secret_cipher.dart';
import 'stored_records.dart';
import 'tunnel_storage.dart';
import 'write_queue.dart';

/// Fields sealed before they reach SharedPreferences. Everything else about a
/// profile stays readable - only credentials are worth the round trip.
const _secretFields = ['password', 'privateKey', 'passphrase'];

class ProfileStorage {
  ProfileStorage({SecretCipher? cipher})
    : _cipher = cipher ?? SecretCipher.instance;

  static const String _profilesKey = 'ssh_profiles';

  /// Shared by every instance: two `ProfileStorage()` objects are two views of
  /// one SharedPreferences key, so a queue per instance would serialise
  /// nothing. Each mutation below is a load-modify-save, and two of those
  /// overlapping means the second reads the state from before the first one's
  /// write and then erases it.
  static final WriteQueue _writes = WriteQueue();

  final SecretCipher _cipher;

  /// Profiles, newest first. Records written before encryption shipped are
  /// rewritten sealed the first time they are read, so the migration needs
  /// no separate step.
  Future<List<SshProfile>> loadProfiles() async {
    final (profiles, sawPlaintext) = await _read();
    if (sawPlaintext) await saveProfiles(profiles);
    return profiles;
  }

  /// Decodes what is on disk. Kept separate from [loadProfiles] so
  /// [saveProfiles] can look at the stored records without re-entering the
  /// migration that calls it. An entry that fails to decode is skipped
  /// instead, so the rest of the profiles are still available.
  Future<(List<SshProfile>, bool)> _read() async {
    final preferences = await SharedPreferences.getInstance();
    final rawProfiles = preferences.getStringList(_profilesKey) ?? <String>[];
    final profiles = <SshProfile>[];
    var sawPlaintext = false;
    for (final rawProfile in rawProfiles) {
      try {
        final json = jsonDecode(rawProfile) as Map<String, dynamic>;
        final id = json['id'] as String;
        for (final field in _secretFields) {
          final value = json[field] as String?;
          if (value == null) continue;
          if (!_cipher.isSealed(value)) sawPlaintext = true;
          json[field] = await _cipher.openListed(value, aad: '$id/$field');
        }
        profiles.add(SshProfile.fromJson(json));
      } catch (_) {}
    }
    profiles.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return (profiles, sawPlaintext);
  }

  /// A secret that could not be opened when the profile was read stays on disk
  /// as it is, rather than being saved as blank.
  Future<void> saveProfiles(List<SshProfile> profiles) async {
    final preferences = await SharedPreferences.getInstance();
    final stored = storedRecordsById(preferences.getStringList(_profilesKey));
    final sorted = [...profiles]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final encoded = <String>[];
    for (final profile in sorted) {
      final json = profile.toJson();
      for (final field in _secretFields) {
        final value = json[field] as String?;
        if (value == null || value.isEmpty) {
          json[field] = _cipher.keepUnopened(
            stored[profile.id]?[field],
            blank: value,
          );
          continue;
        }
        json[field] = await _cipher.seal(value, aad: '${profile.id}/$field');
      }
      encoded.add(jsonEncode(json));
    }
    await preferences.setStringList(_profilesKey, encoded);
  }

  /// See [recordsMissingSecrets].
  Future<Set<String>> missingSecrets() async => recordsMissingSecrets(
    (await SharedPreferences.getInstance()).getStringList(_profilesKey),
    _cipher,
    fields: _secretFields,
  );

  /// See [withoutMissingSecrets].
  Future<void> clearMissingSecrets(String id) => _writes.run(() async {
    final preferences = await SharedPreferences.getInstance();
    final cleaned = await withoutMissingSecrets(
      preferences.getStringList(_profilesKey),
      _cipher,
      id: id,
      fields: _secretFields,
    );
    await preferences.setStringList(_profilesKey, cleaned);
  });

  Future<SshProfile?> getProfile(String profileId) async {
    final profiles = await loadProfiles();
    for (final profile in profiles) {
      if (profile.id == profileId) return profile;
    }
    return null;
  }

  Future<void> addProfile(SshProfile profile) => _writes.run(() async {
    final profiles = await loadProfiles();
    profiles.add(profile);
    await saveProfiles(profiles);
  });

  Future<void> updateProfile(SshProfile profile) => _writes.run(() async {
    final profiles = await loadProfiles();
    final index = profiles.indexWhere((item) => item.id == profile.id);
    if (index == -1) {
      throw StateError('Profile not found.');
    }
    profiles[index] = profile;
    await saveProfiles(profiles);
  });

  /// Replaces the tunnels kept on each machine of [lists], by its id; see
  /// [TunnelStorage.reconcile]. A change that syncs, since the list is there
  /// for the account's other devices.
  Future<void> setPortForwardings(
    Map<String, List<PortForwardingRule>> lists,
  ) => _writes.run(() async {
    final now = DateTime.now();
    await saveProfiles([
      for (final profile in await loadProfiles())
        switch (lists[profile.id]) {
          final rules? => profile.copyWith(
            portForwardings: rules,
            updatedAt: now,
          ),
          null => profile,
        },
    ]);
  });

  /// Deletes the machine and its tunnels. Those go once the machine has:
  /// [TunnelStorage.reconcile] waits for this queue from inside its own.
  Future<void> deleteProfile(String profileId) async {
    await _writes.run(() async {
      final profiles = await loadProfiles();
      profiles.removeWhere((profile) => profile.id == profileId);
      await saveProfiles(profiles);
    });
    await TunnelStorage(profiles: this).forgetMachine(profileId);
  }
}
