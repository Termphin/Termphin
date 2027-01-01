import 'package:termphin/models/port_forwarding_rule.dart';
import 'package:termphin/models/profile_group.dart';
import 'package:termphin/models/saved_password.dart';
import 'package:termphin/models/snippet.dart';
import 'package:termphin/models/ssh_certificate.dart';
import 'package:termphin/models/ssh_key.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/models/tunnel.dart';
import 'package:termphin/services/storage/certificate_storage.dart';
import 'package:termphin/services/storage/group_storage.dart';
import 'package:termphin/services/storage/password_storage.dart';
import 'package:termphin/services/storage/profile_storage.dart';
import 'package:termphin/services/storage/snippet_storage.dart';
import 'package:termphin/services/storage/ssh_key_storage.dart';
import 'package:termphin/services/storage/tunnel_storage.dart';

class FakeProfileStorage extends ProfileStorage {
  FakeProfileStorage([List<SshProfile> profiles = const []])
    : profiles = List.of(profiles);

  List<SshProfile> profiles;
  int loadCount = 0;
  int addCount = 0;
  int updateCount = 0;
  int deleteCount = 0;

  @override
  Future<List<SshProfile>> loadProfiles() async {
    loadCount++;
    return List.of(profiles);
  }

  /// Makes the next [addProfile] throw, so callers can be tested for what they
  /// do when the write fails rather than only when it succeeds.
  bool failNextAdd = false;

  @override
  Future<void> addProfile(SshProfile profile) async {
    if (failNextAdd) {
      failNextAdd = false;
      throw StateError('Storage is unavailable.');
    }
    addCount++;
    profiles.add(profile);
  }

  @override
  Future<void> updateProfile(SshProfile profile) async {
    updateCount++;
    final index = profiles.indexWhere((item) => item.id == profile.id);
    if (index == -1) throw StateError('Profile not found.');
    profiles[index] = profile;
  }

  @override
  Future<void> setPortForwardings(
    Map<String, List<PortForwardingRule>> lists,
  ) async {
    profiles = [
      for (final profile in profiles)
        profile.copyWith(portForwardings: lists[profile.id]),
    ];
  }

  @override
  Future<void> deleteProfile(String profileId) async {
    deleteCount++;
    profiles.removeWhere((profile) => profile.id == profileId);
  }
}

class FakeGroupStorage extends GroupStorage {
  FakeGroupStorage({
    List<ProfileGroup>? initialGroups,
    FakeProfileStorage? profilesStorage,
    SshKeyStorage? keysStorage,
    SnippetStorage? snippetsStorage,
  }) : _groups = initialGroups != null
           ? List.of(initialGroups)
           : [const ProfileGroup(name: GroupStorage.defaultGroup)],
       _fakeProfiles = profilesStorage,
       super(
         profiles: profilesStorage,
         keys: keysStorage,
         snippets: snippetsStorage,
       );

  List<ProfileGroup> _groups;
  final FakeProfileStorage? _fakeProfiles;
  int loadCount = 0;
  int saveCount = 0;

  @override
  Future<List<ProfileGroup>> loadGroups() async {
    loadCount++;
    return List.of(_groups);
  }

  @override
  Future<void> saveGroups(List<ProfileGroup> newGroups) async {
    saveCount++;
    final seen = <String>{};
    for (final g in newGroups) {
      final lower = g.name.toLowerCase();
      if (!seen.add(lower)) {
        throw ArgumentError('Duplicate group: ${g.name}');
      }
    }
    _groups = List.of(newGroups);
  }

  @override
  Future<ProfileGroup> addGroup(String name, {String? colorHex}) async {
    final current = await loadGroups();
    if (current.any((g) => g.name.toLowerCase() == name.toLowerCase())) {
      throw ArgumentError('Group already exists: $name');
    }
    final created = ProfileGroup(name: name, colorHex: colorHex);
    current.add(created);
    await saveGroups(current);
    return created;
  }

  @override
  Future<void> renameGroup(String oldName, String newName) async {
    final current = await loadGroups();
    final index = current.indexWhere((g) => g.name == oldName);
    if (index != -1) {
      current[index] = current[index].copyWith(name: newName);
      await saveGroups(current);
    }
    if (_fakeProfiles != null) {
      for (var i = 0; i < _fakeProfiles.profiles.length; i++) {
        if (_fakeProfiles.profiles[i].group == oldName) {
          _fakeProfiles.profiles[i] = _fakeProfiles.profiles[i].copyWith(
            group: newName,
          );
        }
      }
    }
  }

  @override
  Future<void> updateGroup(
    String oldName, {
    String? name,
    String? colorHex,
    bool clearColor = false,
  }) async {
    final current = await loadGroups();
    final index = current.indexWhere((g) => g.name == oldName);
    if (index != -1) {
      final targetName = name ?? current[index].name;
      final targetColor = clearColor
          ? null
          : (colorHex ?? current[index].colorHex);
      current[index] = ProfileGroup(name: targetName, colorHex: targetColor);
      await saveGroups(current);
    }
    if (name != null && _fakeProfiles != null) {
      for (var i = 0; i < _fakeProfiles.profiles.length; i++) {
        if (_fakeProfiles.profiles[i].group == oldName) {
          _fakeProfiles.profiles[i] = _fakeProfiles.profiles[i].copyWith(
            group: name,
          );
        }
      }
    }
  }

  @override
  Future<void> deleteGroup(String name) async {
    if (name.toLowerCase() == GroupStorage.defaultGroup.toLowerCase()) return;
    final current = await loadGroups();
    current.removeWhere((g) => g.name == name);
    await saveGroups(current);
    if (_fakeProfiles != null) {
      for (var i = 0; i < _fakeProfiles.profiles.length; i++) {
        if (_fakeProfiles.profiles[i].group == name) {
          _fakeProfiles.profiles[i] = _fakeProfiles.profiles[i].copyWith(
            group: GroupStorage.defaultGroup,
          );
        }
      }
    }
  }

  Future<void> reorderGroups(int oldIndex, int newIndex) async {
    final current = await loadGroups();
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final item = current.removeAt(oldIndex);
    current.insert(newIndex, item);
    await saveGroups(current);
  }
}

/// The tunnels in memory, with nothing carried to or from the machines. Its
/// writes go through no queue, which a widget test's clock can strand.
class FakeTunnelStorage extends TunnelStorage {
  FakeTunnelStorage([List<Tunnel> tunnels = const []])
    : tunnels = List.of(tunnels);

  List<Tunnel> tunnels;

  @override
  Future<List<Tunnel>> loadTunnels() async =>
      [...tunnels]..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  @override
  Future<void> saveTunnels(List<Tunnel> tunnels) async =>
      this.tunnels = List.of(tunnels);

  @override
  Future<void> putAll(Iterable<Tunnel> added) async {
    final ids = {for (final tunnel in added) tunnel.id};
    tunnels = [
      for (final tunnel in tunnels)
        if (!ids.contains(tunnel.id)) tunnel,
      ...added,
    ];
  }

  @override
  Future<void> delete(String id) async =>
      tunnels.removeWhere((tunnel) => tunnel.id == id);

  @override
  Future<bool> reconcile() async => false;
}

class FakeSshKeyStorage extends SshKeyStorage {
  FakeSshKeyStorage([List<SshKey> initialKeys = const []])
    : keys = List.of(initialKeys);

  List<SshKey> keys;
  int loadCount = 0;
  int saveCount = 0;
  int deleteCount = 0;
  int updateCount = 0;
  int generateEd25519Count = 0;
  int generateRsaCount = 0;
  int importCount = 0;

  @override
  Future<List<SshKey>> loadKeys() async {
    loadCount++;
    return List.of(keys);
  }

  @override
  Future<void> saveKeys(List<SshKey> newKeys) async {
    saveCount++;
    keys = List.of(newKeys);
  }

  @override
  Future<void> deleteKey(String keyId) async {
    deleteCount++;
    keys.removeWhere((k) => k.id == keyId);
  }

  @override
  Future<void> updateKey(SshKey key) async {
    updateCount++;
    final index = keys.indexWhere((k) => k.id == key.id);
    if (index == -1) throw StateError('Key not found.');
    keys[index] = key;
  }

  @override
  Future<SshKey?> getKey(String id) async {
    try {
      return keys.firstWhere((k) => k.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<SshKey> generateEd25519(String name, {required String group}) async {
    generateEd25519Count++;
    final key = SshKey(
      id: 'fake-ed25519-${keys.length + 1}',
      name: name,
      keyType: SshKeyType.ed25519,
      privateKeyPem:
          '-----BEGIN OPENSSH PRIVATE KEY-----\nfake-ed25519-pem\n-----END OPENSSH PRIVATE KEY-----',
      publicKeyOpenSSH:
          'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFakeEd25519Key $name',
      createdAt: DateTime.now(),
      group: group,
    );
    keys.add(key);
    return key;
  }

  @override
  Future<SshKey> generateRsa(
    String name,
    int bits, {
    required String group,
  }) async {
    generateRsaCount++;
    final keyType = bits == 4096 ? SshKeyType.rsa4096 : SshKeyType.rsa2048;
    final key = SshKey(
      id: 'fake-rsa-${keys.length + 1}',
      name: name,
      keyType: keyType,
      privateKeyPem:
          '-----BEGIN RSA PRIVATE KEY-----\nfake-rsa-pem\n-----END RSA PRIVATE KEY-----',
      publicKeyOpenSSH:
          'ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQDFakeRsaKey $name',
      createdAt: DateTime.now(),
      group: group,
    );
    keys.add(key);
    return key;
  }

  /// What the form handed over, so a test can tell a forwarded passphrase from
  /// one that was collected and dropped on the floor.
  String? lastImportPassphrase;

  @override
  Future<SshKey> importFromPem(
    String name,
    String pem, {
    required String group,
    String? passphrase,
  }) async {
    importCount++;
    lastImportPassphrase = passphrase;
    final key = SshKey(
      id: 'fake-imported-${keys.length + 1}',
      name: name,
      keyType: SshKeyType.ed25519,
      privateKeyPem: pem,
      publicKeyOpenSSH:
          'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFakeImportedKey $name',
      createdAt: DateTime.now(),
      group: group,
    );
    keys.add(key);
    return key;
  }
}

/// In-memory snippets.
///
/// `SnippetStorage` serialises its writes through a **static** queue over real
/// `SharedPreferences`, so a suite that resets the preference statics between
/// tests can leave a later write waiting on a turn that never comes - which
/// reads as a mutation silently not happening rather than as an error.
class FakeSnippetStorage extends SnippetStorage {
  FakeSnippetStorage([List<Snippet> snippets = const []])
    : snippets = List.of(snippets);

  List<Snippet> snippets;

  @override
  Future<List<Snippet>> loadSnippets() async {
    final sorted = List.of(snippets)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return sorted;
  }

  @override
  Future<void> saveSnippets(List<Snippet> value) async {
    snippets = List.of(value);
  }

  @override
  Future<void> addSnippet(Snippet snippet) async => snippets.add(snippet);

  @override
  Future<void> updateSnippet(Snippet snippet) async {
    final index = snippets.indexWhere((item) => item.id == snippet.id);
    if (index == -1) {
      throw StateError('Snippet not found.');
    }
    snippets[index] = snippet;
  }

  @override
  Future<void> deleteSnippet(String snippetId) async {
    snippets.removeWhere((snippet) => snippet.id == snippetId);
  }
}

/// Saved passwords in memory, so a widget test needs no platform storage.
/// In-memory certificates, for the same reason as [FakeSnippetStorage].
class FakeCertificateStorage extends CertificateStorage {
  FakeCertificateStorage([List<SshCertificate> certificates = const []])
    : certificates = List.of(certificates);

  List<SshCertificate> certificates;

  @override
  Future<List<SshCertificate>> loadCertificates() async =>
      List.of(certificates);

  @override
  Future<void> putAll(Iterable<SshCertificate> added) async {
    final ids = {for (final certificate in added) certificate.id};
    certificates = [
      for (final certificate in certificates)
        if (!ids.contains(certificate.id)) certificate,
      ...added,
    ];
  }

  @override
  Future<void> delete(String id) async =>
      certificates.removeWhere((certificate) => certificate.id == id);

  @override
  Future<void> forgetKey(String keyId) async =>
      certificates.removeWhere((certificate) => certificate.keyId == keyId);
}

class FakePasswordStorage extends PasswordStorage {
  FakePasswordStorage([List<SavedPassword> passwords = const []])
    : passwords = List.of(passwords);

  List<SavedPassword> passwords;

  @override
  Future<List<SavedPassword>> loadPasswords() async => List.of(passwords);

  @override
  Future<void> savePasswords(List<SavedPassword> passwords) async =>
      this.passwords = List.of(passwords);

  @override
  Future<void> addPassword(SavedPassword password) async =>
      passwords.add(password);

  @override
  Future<void> updatePassword(SavedPassword password) async => passwords = [
    for (final existing in passwords)
      existing.id == password.id ? password : existing,
  ];

  @override
  Future<void> deletePassword(String id) async =>
      passwords.removeWhere((password) => password.id == id);

  @override
  Future<SavedPassword?> getPassword(String id) async =>
      passwords.where((password) => password.id == id).firstOrNull;

  @override
  Future<void> forgetProfile(String profileId) async => passwords = [
    for (final password in passwords)
      password.copyWith(
        profileIds: [
          for (final id in password.profileIds)
            if (id != profileId) id,
        ],
      ),
  ];
}
