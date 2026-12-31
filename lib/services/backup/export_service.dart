import 'dart:convert';

import '../../models/known_host.dart';
import '../../models/profile_group.dart';
import '../../models/saved_password.dart';
import '../../models/snippet.dart';
import '../../models/ssh_certificate.dart';
import '../../models/ssh_key.dart';
import '../../models/ssh_profile.dart';
import '../../models/tunnel.dart';
import '../../utils/display_host.dart';
import '../settings/setting.dart';
import '../storage/certificate_storage.dart';
import '../storage/group_storage.dart';
import '../storage/known_hosts_store.dart';
import '../storage/password_storage.dart';
import '../storage/profile_storage.dart';
import '../storage/snippet_storage.dart';
import '../storage/ssh_key_storage.dart';
import '../storage/tunnel_storage.dart';
import 'app_preferences_backup.dart';
import 'backup_crypto.dart';
import 'backup_models.dart';
import 'form_factor_settings.dart';

export 'backup_models.dart';

const kLastBackupAtPrefsKey = 'last_backup_at';

/// When a backup was last written from this device, ISO-8601, empty for
/// never. A record of something that happened rather than a preference, so
/// nothing reports it to analytics.
final Setting<String> lastBackupAtSetting = Setting<String>(
  key: kLastBackupAtPrefsKey,
  fallback: '',
  track: false,
  read: (preferences) => preferences.getString(kLastBackupAtPrefsKey) ?? '',
  write: (preferences, value) =>
      preferences.setString(kLastBackupAtPrefsKey, value),
);

class ExportService {
  ExportService({
    ProfileStorage? profileStorage,
    SshKeyStorage? keyStorage,
    SnippetStorage? snippetStorage,
    CertificateStorage? certificateStorage,
    PasswordStorage? passwordStorage,
    TunnelStorage? tunnelStorage,
    KnownHostsStore? knownHosts,
    GroupStorage? groupStorage,
    FormFactor? formFactor,
  }) : _formFactor = formFactor ?? currentFormFactor,
       _profileStorage = profileStorage ?? ProfileStorage(),
       _keyStorage = keyStorage ?? SshKeyStorage(),
       _snippetStorage = snippetStorage ?? SnippetStorage(),
       _certificateStorage = certificateStorage ?? CertificateStorage(),
       _passwordStorage = passwordStorage ?? PasswordStorage(),
       _tunnelStorage =
           tunnelStorage ?? TunnelStorage(profiles: profileStorage),
       _knownHosts = knownHosts ?? KnownHostsStore.instance,
       _groupStorage =
           groupStorage ??
           GroupStorage(
             profiles: profileStorage,
             keys: keyStorage,
             snippets: snippetStorage,
           );

  final ProfileStorage _profileStorage;
  final SshKeyStorage _keyStorage;
  final SnippetStorage _snippetStorage;
  final CertificateStorage _certificateStorage;
  final PasswordStorage _passwordStorage;
  final TunnelStorage _tunnelStorage;
  final KnownHostsStore _knownHosts;
  final GroupStorage _groupStorage;

  /// Which of a backup's per-device values are this device's own.
  final FormFactor _formFactor;

  /// What this device holds, for a screen that wants to say what an export
  /// will contain before it writes one.
  Future<BackupContents> contents() async => BackupContents(
    profiles: (await _profileStorage.loadProfiles()).length,
    sshKeys: (await _keyStorage.loadKeys()).length,
    snippets: (await _snippetStorage.loadSnippets()).length,
    knownHosts: (await _knownHosts.entries()).length,
  );

  /// The backup as JSON, sealed with [passphrase] when one is given.
  ///
  /// A profile's key passphrase is as much a credential as the key it opens,
  /// so it travels with the secrets rather than unconditionally.
  Future<String> exportToJson(
    ExportOptions options, {
    String? passphrase,
  }) async {
    final data = <String, dynamic>{
      'format': kBackupFormat,
      'version': kBackupVersion,
      'exportedAt': DateTime.now().toIso8601String(),
    };

    final groups = await _groupStorage.loadGroups();
    data['groups'] = groups.map((g) => g.toJson()).toList();

    if (options.includeProfiles) {
      final profiles = await _profileStorage.loadProfiles();
      data['profiles'] = profiles.map((p) {
        final json = Map<String, dynamic>.from(p.toJson());
        if (!options.includePasswords) json.remove('password');
        if (!options.includeInlinePrivateKeys) json.remove('privateKey');
        if (!options.includePasswords && !options.includeInlinePrivateKeys) {
          json.remove('passphrase');
        }
        return json;
      }).toList();
      final tunnels = await _tunnelStorage.loadTunnels();
      data['tunnels'] = tunnels.map((t) => t.toJson()).toList();
    }

    if (options.includeSshKeys) {
      final keys = await _keyStorage.loadKeys();
      data['sshKeys'] = keys.map((k) => k.toJson()).toList();
      final certificates = await _certificateStorage.loadCertificates();
      data['certificates'] = certificates.map((c) => c.toJson()).toList();
    }

    if (options.includeSnippets) {
      final snippets = await _snippetStorage.loadSnippets();
      data['snippets'] = snippets.map((s) => s.toJson()).toList();
    }

    if (options.includePasswords) {
      final passwords = await _passwordStorage.loadPasswords();
      data['savedPasswords'] = passwords.map((p) => p.toJson()).toList();
    }

    if (options.includeKnownHosts) {
      final hosts = await _knownHosts.entries();
      data['knownHosts'] = hosts.map((h) => h.toJson()).toList();
    }

    if (options.includeTerminalSettings) {
      data['terminalSettings'] = await exportTerminalSettings(
        formFactor: _formFactor,
      );
    }

    if (options.includeAppPreferences) {
      data['appPreferences'] = await exportAppPreferences(
        formFactor: _formFactor,
      );
    }

    final json = const JsonEncoder.withIndent('  ').convert(data);
    if (passphrase == null || passphrase.isEmpty) return json;
    return encryptBackup(json, passphrase);
  }

  /// Reads [raw] as a backup and lists what is in it against what this device
  /// already has.
  ///
  /// Throws [BackupFormatException]: [BackupProblem.notABackup] for a file
  /// carrying neither our marker nor a single known section,
  /// [BackupProblem.unsupportedVersion] for one written by a newer build, and
  /// [BackupProblem.passphraseRequired] for a sealed file reached without one.
  ///
  /// Files written before the format marker existed are still ours; they are
  /// recognised by a version plus at least one section we know how to read.
  Future<ImportPreview> inspect(String raw, {String? passphrase}) async {
    var payloadRaw = raw;
    var wasEncrypted = false;
    if (isEncryptedBackup(raw)) {
      if (passphrase == null || passphrase.isEmpty) {
        throw const BackupFormatException(BackupProblem.passphraseRequired);
      }
      payloadRaw = await decryptBackup(raw, passphrase);
      wasEncrypted = true;
    }

    final Map<String, dynamic> data;
    final decoded = _tryDecode(payloadRaw);
    if (decoded == null) {
      throw const BackupFormatException(BackupProblem.notABackup);
    }
    data = decoded;

    final version = (data['version'] as num?)?.toInt();
    final looksLikeOurs =
        data['format'] == kBackupFormat ||
        (version != null && _knownSections.any(data.containsKey));
    if (!looksLikeOurs) {
      throw const BackupFormatException(BackupProblem.notABackup);
    }
    if (version == null ||
        version < kMinBackupVersion ||
        version > kBackupVersion) {
      throw const BackupFormatException(BackupProblem.unsupportedVersion);
    }

    final rawDate = data['exportedAt'] as String?;
    final exportedAt = rawDate != null
        ? (DateTime.tryParse(rawDate) ?? DateTime.now())
        : DateTime.now();

    final existingProfiles = {
      for (final profile in await _profileStorage.loadProfiles()) profile.id,
    };
    final existingKeys = {
      for (final key in await _keyStorage.loadKeys()) key.id,
    };
    final existingSnippets = {
      for (final snippet in await _snippetStorage.loadSnippets()) snippet.id,
    };
    final existingPasswords = {
      for (final password in await _passwordStorage.loadPasswords())
        password.id,
    };
    final existingHosts = {
      for (final host in await _knownHosts.entries()) host.slot,
    };
    final existingGroupNames = {
      for (final group in await _groupStorage.loadGroups())
        group.name.toLowerCase(),
    };

    return ImportPreview(
      version: version,
      exportedAt: exportedAt,
      wasEncrypted: wasEncrypted,
      payload: data,
      profiles: [
        for (final profile in _decodeProfiles(data))
          BackupItem(
            id: profile.id,
            label: profile.name,
            detail: '${profile.username}@${profile.host}',
            exists: existingProfiles.contains(profile.id),
          ),
      ],
      sshKeys: [
        for (final key in _decodeKeys(data))
          BackupItem(
            id: key.id,
            label: key.name,
            detail: key.typeLabel,
            exists: existingKeys.contains(key.id),
          ),
      ],
      snippets: [
        for (final snippet in _decodeSnippets(data))
          BackupItem(
            id: snippet.id,
            label: snippet.name,
            detail: snippet.command,
            exists: existingSnippets.contains(snippet.id),
          ),
      ],
      savedPasswords: [
        for (final password in _decodeSavedPasswords(data))
          BackupItem(
            id: password.id,
            label: password.name,
            exists: existingPasswords.contains(password.id),
          ),
      ],
      knownHosts: [
        for (final host in _decodeKnownHosts(data))
          BackupItem(
            id: host.slot,
            label: '${displayHost(host.host)}:${host.port}',
            detail: host.keyType,
            exists: existingHosts.contains(host.slot),
          ),
      ],
      groups: [
        for (final group in _decodeGroups(data))
          BackupItem(
            id: group.name,
            label: group.name,
            detail: group.colorHex,
            exists: existingGroupNames.contains(group.name.toLowerCase()),
          ),
      ],
      hasTerminalSettings: data['terminalSettings'] is Map,
      hasAppPreferences: data['appPreferences'] is Map,
    );
  }

  /// Inspects [raw] and imports it in one go, for callers holding only the
  /// file's text.
  Future<ImportResult> importFromJson(
    String raw,
    ImportOptions options, {
    String? passphrase,
  }) async => importBackup(await inspect(raw, passphrase: passphrase), options);

  /// Writes [preview]'s payload onto this device per [options].
  Future<ImportResult> importBackup(
    ImportPreview preview,
    ImportOptions options,
  ) async {
    final data = preview.payload;
    final replace = options.conflicts == ImportConflicts.replace;

    final (groups, groupCount) = await _importGroups(data);
    final (profiles, profileCount) = await _merge(
      options.mergeProfiles ? _decodeProfiles(data) : const <SshProfile>[],
      idOf: (profile) => profile.id,
      selection: options.profileIds,
      replace: replace,
      load: _profileStorage.loadProfiles,
      save: _profileStorage.saveProfiles,
    );
    final (tunnels, tunnelCount) = options.mergeProfiles
        ? await _importTunnels(data, options, replace: replace)
        : (const <Tunnel>[], const ImportCount());
    final (keys, keyCount) = await _merge(
      options.mergeSshKeys ? _decodeKeys(data) : const <SshKey>[],
      idOf: (key) => key.id,
      selection: options.sshKeyIds,
      replace: replace,
      load: _keyStorage.loadKeys,
      save: _keyStorage.saveKeys,
    );
    final certificateCount = options.mergeSshKeys
        ? await _importCertificates(data, options, replace: replace)
        : const ImportCount();
    final (snippets, snippetCount) = await _merge(
      options.importSnippets ? _decodeSnippets(data) : const <Snippet>[],
      idOf: (snippet) => snippet.id,
      selection: options.snippetIds,
      replace: replace,
      load: _snippetStorage.loadSnippets,
      save: _snippetStorage.saveSnippets,
    );
    final (_, passwordCount) = await _merge(
      options.importSavedPasswords
          ? _decodeSavedPasswords(data)
          : const <SavedPassword>[],
      idOf: (password) => password.id,
      selection: options.savedPasswordIds,
      replace: replace,
      load: _passwordStorage.loadPasswords,
      save: _passwordStorage.savePasswords,
    );
    final hostCount = options.importKnownHosts
        ? await _importKnownHosts(data, options, replace: replace)
        : const ImportCount();

    var terminalImported = false;
    if (options.importTerminalSettings && data['terminalSettings'] is Map) {
      await importTerminalSettings(
        Map<String, dynamic>.from(data['terminalSettings'] as Map),
        formFactor: _formFactor,
      );
      terminalImported = true;
    }

    var preferencesImported = false;
    if (options.importAppPreferences && data['appPreferences'] is Map) {
      await importAppPreferences(
        Map<String, dynamic>.from(data['appPreferences'] as Map),
        formFactor: _formFactor,
      );
      preferencesImported = true;
    }

    final recordGroups = await _addMissingGroups(groups, [
      for (final profile in profiles) profile.group,
      for (final key in keys) key.group,
      for (final snippet in snippets) snippet.group,
      for (final tunnel in tunnels) tunnel.group,
    ]);

    final (missingKey, missingJumpHost) = await _danglingReferences(profiles);

    return ImportResult(
      profiles: profileCount,
      tunnels: tunnelCount,
      sshKeys: keyCount,
      certificates: certificateCount,
      snippets: snippetCount,
      knownHosts: hostCount,
      groups: ImportCount(
        added: groupCount.added + recordGroups,
        skipped: groupCount.skipped,
      ),
      savedPasswords: passwordCount,
      terminalSettings: terminalImported,
      appPreferences: preferencesImported,
      profilesMissingKey: missingKey,
      profilesMissingJumpHost: missingJumpHost,
    );
  }

  /// Groups merge by name: the file's order wins, and groups only this
  /// device has follow it, but an existing group keeps its own name and
  /// colour rather than taking the incoming one's. Returns the groups there
  /// are now.
  Future<(List<ProfileGroup>, ImportCount)> _importGroups(
    Map<String, dynamic> data,
  ) async {
    final existing = await _groupStorage.loadGroups();
    if (!data.containsKey('groups')) return (existing, const ImportCount());
    final byName = {
      for (final group in existing) group.name.toLowerCase(): group,
    };
    final merged = <String, ProfileGroup>{};
    var added = 0;
    for (final group in _decodeGroups(data)) {
      final name = group.name.trim();
      final id = name.toLowerCase();
      if (name.isEmpty || merged.containsKey(id)) continue;
      if (!byName.containsKey(id)) added++;
      merged[id] =
          byName[id] ?? ProfileGroup(name: name, colorHex: group.colorHex);
    }
    final skipped = merged.length - added;
    for (final MapEntry(:key, :value) in byName.entries) {
      merged.putIfAbsent(key, () => value);
    }
    final groups = merged.values.toList();
    await _groupStorage.saveGroups(groups);
    return (groups, ImportCount(added: added, skipped: skipped));
  }

  /// Creates every group [names] mentions that [groups] lacks, and says how
  /// many that was. A record in a group that is not on the list would show up
  /// in a section nobody made.
  Future<int> _addMissingGroups(
    List<ProfileGroup> groups,
    Iterable<String> names,
  ) async {
    final known = {for (final group in groups) group.name.toLowerCase()};
    final missing = [
      for (final name in names.map((name) => name.trim()))
        if (name.isNotEmpty && known.add(name.toLowerCase()))
          ProfileGroup(name: name, colorHex: null),
    ];
    if (missing.isNotEmpty) {
      await _groupStorage.saveGroups([...groups, ...missing]);
    }
    return missing.length;
  }

  /// Takes the records of [incoming] that [_choose] lets through into the list
  /// [load] and [save] keep, and returns them.
  Future<(List<T>, ImportCount)> _merge<T>(
    List<T> incoming, {
    required String Function(T record) idOf,
    required Set<String>? selection,
    required bool replace,
    required Future<List<T>> Function() load,
    required Future<void> Function(List<T> records) save,
  }) async {
    final byId = {for (final record in await load()) idOf(record): record};
    final (chosen, count) = _choose(
      incoming,
      idOf: idOf,
      existing: byId.keys,
      wanted: (record) => _wanted(selection, idOf(record)),
      replace: replace,
    );
    if (chosen.isNotEmpty) {
      for (final record in chosen) {
        byId[idOf(record)] = record;
      }
      await save(byId.values.toList());
    }
    return (chosen, count);
  }

  /// The records to take: the [wanted] ones, less those already here unless
  /// they [replace] what is.
  (List<T>, ImportCount) _choose<T>(
    List<T> incoming, {
    required String Function(T record) idOf,
    required Iterable<String> existing,
    required bool Function(T record) wanted,
    required bool replace,
  }) {
    final taken = existing.toSet();
    final chosen = <T>[];
    var replaced = 0;
    for (final record in incoming) {
      final clash = taken.contains(idOf(record));
      if (!wanted(record) || (clash && !replace)) continue;
      taken.add(idOf(record));
      chosen.add(record);
      if (clash) replaced++;
    }
    return (
      chosen,
      ImportCount(
        added: chosen.length - replaced,
        replaced: replaced,
        skipped: incoming.length - chosen.length,
      ),
    );
  }

  Future<ImportCount> _importKnownHosts(
    Map<String, dynamic> data,
    ImportOptions options, {
    required bool replace,
  }) async {
    final (chosen, count) = _choose(
      _decodeKnownHosts(data),
      idOf: (host) => host.slot,
      existing: (await _knownHosts.entries()).map((host) => host.slot),
      wanted: (host) => _wanted(options.knownHostSlots, host.slot),
      replace: replace,
    );
    for (final host in chosen) {
      await _knownHosts.trust(host);
    }
    return count;
  }

  /// The certificates of the keys that were wanted. One whose key did not end
  /// up here is left out, since it is good for nothing else.
  Future<ImportCount> _importCertificates(
    Map<String, dynamic> data,
    ImportOptions options, {
    required bool replace,
  }) async {
    final keyIds = {for (final key in await _keyStorage.loadKeys()) key.id};
    final existing = await _certificateStorage.loadCertificates();
    final (chosen, count) = _choose(
      _decodeCertificates(data),
      idOf: (certificate) => certificate.id,
      existing: existing.map((certificate) => certificate.id),
      wanted: (certificate) =>
          _wanted(options.sshKeyIds, certificate.keyId) &&
          keyIds.contains(certificate.keyId),
      replace: replace,
    );
    if (chosen.isNotEmpty) await _certificateStorage.putAll(chosen);
    return count;
  }

  /// The tunnels of the machines that were wanted. One whose machine did not
  /// end up here is left out, since it leads nowhere without it.
  Future<(List<Tunnel>, ImportCount)> _importTunnels(
    Map<String, dynamic> data,
    ImportOptions options, {
    required bool replace,
  }) async {
    final machines = {
      for (final profile in await _profileStorage.loadProfiles()) profile.id,
    };
    final existing = await _tunnelStorage.loadTunnels();
    final (chosen, count) = _choose(
      _decodeTunnels(data),
      idOf: (tunnel) => tunnel.id,
      existing: existing.map((tunnel) => tunnel.id),
      wanted: (tunnel) =>
          _wanted(options.profileIds, tunnel.profileId) &&
          machines.contains(tunnel.profileId),
      replace: replace,
    );
    if (chosen.isNotEmpty) await _tunnelStorage.putAll(chosen);
    return (chosen, count);
  }

  /// Profiles that landed pointing at something that did not - a key left out
  /// of the selection, or a bastion profile skipped as a duplicate.
  Future<(List<String>, List<String>)> _danglingReferences(
    List<SshProfile> imported,
  ) async {
    if (imported.isEmpty) return (const <String>[], const <String>[]);
    final keyIds = {for (final key in await _keyStorage.loadKeys()) key.id};
    final profileIds = {
      for (final profile in await _profileStorage.loadProfiles()) profile.id,
    };
    final missingKey = <String>[];
    final missingJumpHost = <String>[];
    for (final profile in imported) {
      final keyId = profile.sshKeyId;
      if (keyId != null && keyId.isNotEmpty && !keyIds.contains(keyId)) {
        missingKey.add(profile.name);
      }
      final jumpId = profile.jumpHostProfileId;
      if (jumpId != null && jumpId.isNotEmpty && !profileIds.contains(jumpId)) {
        missingJumpHost.add(profile.name);
      }
    }
    return (missingKey, missingJumpHost);
  }

  static const _knownSections = [
    'profiles',
    'sshKeys',
    'snippets',
    'savedPasswords',
    'knownHosts',
    'groups',
    'terminalSettings',
    'appPreferences',
  ];

  Map<String, dynamic>? _tryDecode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  List<SshProfile> _decodeProfiles(Map<String, dynamic> data) =>
      _decodeList(data['profiles'], SshProfile.fromJson);

  List<SshKey> _decodeKeys(Map<String, dynamic> data) =>
      _decodeList(data['sshKeys'], SshKey.fromJson);

  List<SshCertificate> _decodeCertificates(Map<String, dynamic> data) =>
      _decodeList(data['certificates'], SshCertificate.fromJson);

  List<Tunnel> _decodeTunnels(Map<String, dynamic> data) =>
      _decodeList(data['tunnels'], Tunnel.fromJson);

  List<Snippet> _decodeSnippets(Map<String, dynamic> data) =>
      _decodeList(data['snippets'], Snippet.fromJson);

  List<SavedPassword> _decodeSavedPasswords(Map<String, dynamic> data) =>
      _decodeList(data['savedPasswords'], SavedPassword.fromJson);

  List<KnownHost> _decodeKnownHosts(Map<String, dynamic> data) =>
      _decodeList(data['knownHosts'], KnownHost.fromJson);

  List<ProfileGroup> _decodeGroups(Map<String, dynamic> data) =>
      _decodeList(data['groups'], ProfileGroup.fromJson);

  /// Drops the records it cannot read rather than failing the whole file -
  /// one corrupted entry should not cost the other forty.
  List<T> _decodeList<T>(
    Object? raw,
    T Function(Map<String, dynamic> json) decode,
  ) {
    if (raw is! List) return const [];
    final out = <T>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      try {
        out.add(decode(Map<String, dynamic>.from(entry)));
      } catch (_) {}
    }
    return out;
  }
}

bool _wanted(Set<String>? selection, String id) =>
    selection == null || selection.contains(id);
