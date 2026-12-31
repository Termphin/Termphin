import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../../models/known_host.dart';
import '../../models/profile_group.dart';
import '../../models/saved_password.dart';
import '../../models/snippet.dart';
import '../../models/ssh_certificate.dart';
import '../../models/ssh_key.dart';
import '../../models/ssh_profile.dart';
import '../../models/tunnel.dart';
import '../realtime/presence_keys.dart';
import '../storage/certificate_storage.dart';
import '../storage/group_storage.dart';
import '../storage/known_hosts_store.dart';
import '../storage/password_storage.dart';
import '../storage/profile_storage.dart';
import '../storage/snippet_storage.dart';
import '../storage/ssh_key_storage.dart';
import '../storage/tunnel_storage.dart';
import 'settings_sync.dart';
import 'sync_engine.dart';

/// Kinds of record synced, as named in the payload.
abstract final class SyncKind {
  static const profile = 'profile';
  static const key = 'key';
  static const snippet = 'snippet';
  static const groups = 'groups';
  static const knownHost = 'knownHost';
  static const presenceKey = 'presenceKey';
  static const password = 'password';
  static const certificate = 'certificate';
  static const tunnel = 'tunnel';
}

/// What changes on this device besides the machine, key, snippet and group
/// lists and still has to reach the account: the synced preferences and the
/// presence keys. A key learned on connecting used to wait for the next
/// unrelated sync, so another device showed the machine online for minutes
/// without being able to read its sessions.
Listenable syncedLocalChanges({PresenceKeyStore? presence}) => Listenable.merge(
  [...SettingsSync.listenables, (presence ?? presenceKeys).changes],
);

/// This device's machines, keys, certificates, saved passwords, tunnels,
/// snippets, groups, pinned host keys, the keys that open its machines' live status ([PresenceKeyStore]) and the
/// preferences that follow the account ([SettingsSync]), as [SyncRecord]s.
///
/// A presence key has no time of its own; a conflict - two devices setting
/// the same machine up with different keys - takes the account's copy. A
/// presence key is never deleted by sync: an app from before keys were
/// synced does not know the kind and deletes what it pulls, so a deletion
/// arriving for one is ignored. A key goes with its machine instead, when
/// the machine is deleted here or by sync.
///
/// A record carries what the device itself stores - a machine with its
/// password and inline key, a key with its private half. That is safe to
/// hand over only because the engine seals every record before it leaves.
///
/// The group list is one record: groups are keyed by name and ordered, and
/// a list merged entry by entry would lose the order. Pinned host keys have
/// no timestamp of their own, so theirs is the time they were pinned.
class StorageSyncLocal implements SyncLocal {
  StorageSyncLocal({
    ProfileStorage? profiles,
    SshKeyStorage? keys,
    CertificateStorage? certificates,
    PasswordStorage? passwords,
    SnippetStorage? snippets,
    GroupStorage? groups,
    KnownHostsStore? knownHosts,
    SettingsSync? settings,
    PresenceKeyStore? presence,
    TunnelStorage? tunnels,
  }) : _settings = settings ?? SettingsSync(),
       _presence = presence ?? presenceKeys,
       _profiles = profiles ?? ProfileStorage(),
       _keys = keys ?? SshKeyStorage(),
       _certificates = certificates ?? CertificateStorage(),
       _passwords = passwords ?? PasswordStorage(),
       _snippets = snippets ?? SnippetStorage(),
       _groups = groups ?? GroupStorage(),
       _knownHosts = knownHosts ?? KnownHostsStore.instance,
       _tunnels = tunnels ?? TunnelStorage(profiles: profiles);

  final ProfileStorage _profiles;
  final SshKeyStorage _keys;
  final CertificateStorage _certificates;
  final PasswordStorage _passwords;
  final SnippetStorage _snippets;
  final GroupStorage _groups;
  final KnownHostsStore _knownHosts;
  final SettingsSync _settings;
  final PresenceKeyStore _presence;
  final TunnelStorage _tunnels;

  /// The id of the one group-list record.
  static const groupsId = 'all';

  /// When the group list last changed here, for settling a conflict with
  /// another device's list. Groups carry no time of their own.
  DateTime groupsChangedAt = DateTime.fromMillisecondsSinceEpoch(
    0,
    isUtc: true,
  );

  @override
  Future<List<SyncRecord>> readAll() async {
    final groups = await _groups.loadGroups();
    final lostProfiles = await _profiles.missingSecrets();
    final lostKeys = await _keys.missingSecrets();
    final lostPasswords = await _passwords.missingSecrets();
    return [
      for (final profile in await _profiles.loadProfiles())
        SyncRecord(
          kind: SyncKind.profile,
          id: profile.id,
          data: profile.toJson(),
          updatedAt: profile.updatedAt,
          missingSecrets: lostProfiles.contains(profile.id),
        ),
      for (final key in await _keys.loadKeys())
        SyncRecord(
          kind: SyncKind.key,
          id: key.id,
          data: key.toJson(),
          updatedAt: key.updatedAt,
          missingSecrets: lostKeys.contains(key.id),
        ),
      for (final certificate in await _certificates.loadCertificates())
        SyncRecord(
          kind: SyncKind.certificate,
          id: certificate.id,
          data: certificate.toJson(),
          updatedAt: certificate.updatedAt,
        ),
      for (final password in await _passwords.loadPasswords())
        SyncRecord(
          kind: SyncKind.password,
          id: password.id,
          data: password.toJson(),
          updatedAt: password.updatedAt,
          missingSecrets: lostPasswords.contains(password.id),
        ),
      for (final snippet in await _snippets.loadSnippets())
        SyncRecord(
          kind: SyncKind.snippet,
          id: snippet.id,
          data: snippet.toJson(),
          updatedAt: snippet.updatedAt,
        ),
      for (final tunnel in await _tunnels.loadTunnels())
        SyncRecord(
          kind: SyncKind.tunnel,
          id: tunnel.id,
          data: tunnel.toJson(),
          updatedAt: tunnel.updatedAt,
        ),
      SyncRecord(
        kind: SyncKind.groups,
        id: groupsId,
        data: {
          'groups': [for (final group in groups) group.toJson()],
        },
        updatedAt: groupsChangedAt,
      ),
      for (final host in await _knownHosts.entries())
        SyncRecord(
          kind: SyncKind.knownHost,
          id: host.slot,
          data: host.toJson(),
          updatedAt: host.addedAt,
        ),
      for (final MapEntry(key: profileId, value: key)
          in (await _presence.all()).entries)
        SyncRecord(
          kind: SyncKind.presenceKey,
          id: profileId,
          data: presenceKeyData(key),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        ),
      ...await _settings.readAll(),
    ];
  }

  @override
  bool stores(String kind) => const {
    SyncKind.profile,
    SyncKind.key,
    SyncKind.snippet,
    SyncKind.groups,
    SyncKind.knownHost,
    SyncKind.presenceKey,
    SyncKind.password,
    SyncKind.certificate,
    SyncKind.tunnel,
    kSettingKind,
  }.contains(kind);

  @override
  Future<void> upsert(SyncRecord record) async {
    switch (record.kind) {
      case SyncKind.profile:
        final profile = SshProfile.fromJson(record.data);
        await _profiles.clearMissingSecrets(profile.id);
        if (await _profiles.getProfile(profile.id) == null) {
          await _profiles.addProfile(profile);
        } else {
          await _profiles.updateProfile(profile);
        }
      case SyncKind.key:
        final key = SshKey.fromJson(record.data);
        await _keys.clearMissingSecrets(key.id);
        final keys = await _keys.loadKeys();
        final index = keys.indexWhere((existing) => existing.id == key.id);
        if (index == -1) {
          keys.add(key);
        } else {
          keys[index] = key;
        }
        await _keys.saveKeys(keys);
      case SyncKind.certificate:
        await _certificates.put(SshCertificate.fromJson(record.data));
      case SyncKind.password:
        final password = SavedPassword.fromJson(record.data);
        await _passwords.clearMissingSecrets(password.id);
        if (await _passwords.getPassword(password.id) == null) {
          await _passwords.addPassword(password);
        } else {
          await _passwords.updatePassword(password);
        }
      case SyncKind.snippet:
        final snippet = Snippet.fromJson(record.data);
        final snippets = await _snippets.loadSnippets();
        if (snippets.any((existing) => existing.id == snippet.id)) {
          await _snippets.updateSnippet(snippet);
        } else {
          await _snippets.addSnippet(snippet);
        }
      case SyncKind.tunnel:
        await _tunnels.put(Tunnel.fromJson(record.data));
      case SyncKind.groups:
        final list = record.data['groups'];
        if (list is! List) return;
        await _groups.saveGroups([
          for (final item in list)
            if (item is Map)
              ProfileGroup.fromJson(item.cast<String, dynamic>()),
        ]);
        groupsChangedAt = clock.now().toUtc();
      case SyncKind.knownHost:
        await _knownHosts.trust(KnownHost.fromJson(record.data));
      case SyncKind.presenceKey:
        final key = presenceKeyFromData(record.data);
        if (key != null) await _presence.remember(record.id, key);
      case kSettingKind:
        await _settings.upsert(record);
    }
  }

  @override
  Future<void> delete(String kind, String id) async {
    switch (kind) {
      case SyncKind.profile:
        await _profiles.deleteProfile(id);
        await _presence.forget(id);
      case SyncKind.key:
        await _keys.deleteKey(id);
      case SyncKind.certificate:
        await _certificates.delete(id);
      case SyncKind.password:
        await _passwords.deletePassword(id);
      case SyncKind.snippet:
        await _snippets.deleteSnippet(id);
      case SyncKind.tunnel:
        await _tunnels.delete(id);
      case SyncKind.knownHost:
        await _knownHosts.forgetSlot(id);
      case SyncKind.presenceKey:
        return;
      case SyncKind.groups || kSettingKind:
        return;
    }
  }
}
