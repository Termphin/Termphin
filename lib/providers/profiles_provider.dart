import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/port_forwarding_rule.dart';
import '../models/ssh_profile.dart';
import '../services/analytics/analytics_service.dart';
import '../services/push/push_service.dart';
import '../services/realtime/presence_keys.dart';
import '../services/ssh/remote_agent_service.dart';
import '../services/storage/group_storage.dart';
import '../services/storage/profile_storage.dart';
import '../services/terminal/local_agent_service.dart';
import 'saved_passwords_provider.dart';

/// The version of the `termphin-agent` this build carries and puts on the
/// user's servers, null when it cannot be read.
final bundledAgentVersionProvider = FutureProvider<String?>((ref) async {
  try {
    return await bundledAgentVersion();
  } catch (_) {
    return null;
  }
});

/// Whether the bundled `termphin-agent` manifest is recent enough for local
/// desktop sessions (`>= localSessionsSinceVersion`).
final localSessionsSupportedProvider = FutureProvider<bool>((ref) async {
  final version = await ref.watch(bundledAgentVersionProvider.future);
  return supportsLocalSessionsVersion(version);
});

/// What forgets a deleted machine's keys on the account: indirection so
/// tests can tell it was asked.
final machineForgetterProvider = Provider<Future<void> Function(String)>(
  (ref) => PushService.instance.forgetMachine,
);

final profileStorageProvider = Provider<ProfileStorage>((ref) {
  return ProfileStorage();
});

final profilesProvider = NotifierProvider<ProfilesNotifier, List<SshProfile>>(
  ProfilesNotifier.new,
);

class ProfilesNotifier extends Notifier<List<SshProfile>> {
  late final ProfileStorage _storage;
  static const Uuid _uuid = Uuid();

  /// Completes once the saved machines have been read for the first time.
  /// Until then the list is empty because nobody has looked, not because
  /// there are none.
  Future<void> get loaded => _loaded;
  Future<void> _loaded = Future.value();

  @override
  List<SshProfile> build() {
    _storage = ref.read(profileStorageProvider);
    _loaded = loadProfiles();
    return const [];
  }

  Future<void> loadProfiles() async {
    final profiles = await _storage.loadProfiles();
    if (!ref.mounted) return;
    state = profiles;
  }

  /// Reports the creation event before the reload, so a storage failure
  /// above cannot be counted as an activation.
  Future<void> addProfile({
    required String name,
    required String host,
    required int port,
    required String username,
    required AuthMethod authMethod,
    String? password,
    String? savedPasswordId,
    String? privateKey,
    String? passphrase,
    String? sshKeyId,
    List<PortForwardingRule>? portForwardings,
    String group = GroupStorage.defaultGroup,
    String? iconName,
    String? colorHex,
    List<String>? fallbackHosts,
    bool? mainHostFirst,
    String? jumpHostProfileId,
    bool? serverNotifications,
    bool? useAgent,
  }) async {
    final profile = SshProfile(
      id: _uuid.v4(),
      name: name.trim(),
      host: host.trim(),
      port: port,
      username: username.trim(),
      authMethod: authMethod,
      password: authMethod == AuthMethod.password ? password : null,
      savedPasswordId: authMethod == AuthMethod.password
          ? savedPasswordId
          : null,
      privateKey: (authMethod == AuthMethod.privateKey && sshKeyId == null)
          ? privateKey
          : null,
      passphrase: authMethod == AuthMethod.privateKey ? passphrase : null,
      sshKeyId: authMethod == AuthMethod.privateKey ? sshKeyId : null,
      createdAt: DateTime.now(),
      portForwardings: portForwardings ?? [],
      group: group,
      iconName: iconName,
      colorHex: colorHex,
      fallbackHosts: fallbackHosts ?? [],
      mainHostFirst: mainHostFirst ?? true,
      jumpHostProfileId: jumpHostProfileId,
      serverNotifications: serverNotifications ?? true,
      useAgent: useAgent ?? true,
    );

    await _storage.addProfile(profile);
    unawaited(
      AnalyticsService.instance.capture(
        AnalyticsEvent.profileCreated,
        properties: {AnalyticsProperty.authMethod: profile.authMethod.name},
      ),
    );
    await loadProfiles();
  }

  Future<void> updateProfile(
    SshProfile existingProfile, {
    required String name,
    required String host,
    required int port,
    required String username,
    required AuthMethod authMethod,
    String? password,
    String? savedPasswordId,
    String? privateKey,
    String? passphrase,
    String? sshKeyId,
    List<PortForwardingRule>? portForwardings,
    String? group,
    String? iconName,
    String? colorHex,
    List<String>? fallbackHosts,
    bool? mainHostFirst,
    String? jumpHostProfileId,
    bool? serverNotifications,
    bool? useAgent,
  }) async {
    final updated = existingProfile.copyWith(
      name: name.trim(),
      host: host.trim(),
      port: port,
      username: username.trim(),
      authMethod: authMethod,
      password: authMethod == AuthMethod.password ? password : null,
      savedPasswordId: authMethod == AuthMethod.password
          ? savedPasswordId
          : null,
      privateKey: (authMethod == AuthMethod.privateKey && sshKeyId == null)
          ? privateKey
          : null,
      passphrase: authMethod == AuthMethod.privateKey ? passphrase : null,
      sshKeyId: authMethod == AuthMethod.privateKey ? sshKeyId : null,
      clearSshKeyId: authMethod != AuthMethod.privateKey || sshKeyId == null,
      clearPrivateKey: authMethod != AuthMethod.privateKey || sshKeyId != null,
      clearPassword: authMethod != AuthMethod.password,
      clearSavedPasswordId:
          authMethod != AuthMethod.password || savedPasswordId == null,
      clearPassphrase: authMethod != AuthMethod.privateKey,
      updatedAt: DateTime.now(),
      portForwardings: portForwardings,
      group: group,
      iconName: iconName,
      colorHex: colorHex,
      fallbackHosts: fallbackHosts,
      mainHostFirst: mainHostFirst,
      jumpHostProfileId: jumpHostProfileId,
      clearJumpHost: jumpHostProfileId == null,
      serverNotifications: serverNotifications,
      useAgent: useAgent,
    );

    await _storage.updateProfile(updated);
    await loadProfiles();
  }

  /// Deletes the machine, and with it the key that opened its live status
  /// and its relay keys on the account ([PushService.forgetMachine]).
  Future<void> deleteProfile(String id) async {
    await _storage.deleteProfile(id);
    await ref.read(passwordStorageProvider).forgetProfile(id);
    await presenceKeys.forget(id);
    await loadProfiles();
    unawaited(ref.read(machineForgetterProvider)(id));
  }

  Future<void> touchLastConnected(String id) async {
    final profiles = await _storage.loadProfiles();
    final index = profiles.indexWhere((p) => p.id == id);
    if (index == -1) return;
    final updated = profiles[index].copyWith(lastConnectedAt: DateTime.now());
    await _storage.updateProfile(updated);
    await loadProfiles();
  }

  /// Sets the machine's own notifications setting from before the bell
  /// ([SshProfile.serverNotifications]), as a change that syncs: devices on
  /// an earlier version keep its server quiet by it.
  Future<void> setServerNotifications(String id, bool on) async {
    final profiles = await _storage.loadProfiles();
    final index = profiles.indexWhere((p) => p.id == id);
    if (index == -1 || profiles[index].serverNotifications == on) return;
    final updated = profiles[index].copyWith(
      serverNotifications: on,
      updatedAt: DateTime.now(),
    );
    await _storage.updateProfile(updated);
    await loadProfiles();
  }

  /// Records which of [SshProfile.connectionCandidates] actually answered,
  /// so the next connection attempt tries it first instead of failing
  /// against dead addresses ahead of it in the queue every time.
  Future<void> updateLastGoodHost(String id, String host) async {
    final profiles = await _storage.loadProfiles();
    final index = profiles.indexWhere((p) => p.id == id);
    if (index == -1 || profiles[index].lastGoodHost == host) return;
    final updated = profiles[index].copyWith(lastGoodHost: host);
    await _storage.updateProfile(updated);
    await loadProfiles();
  }
}
