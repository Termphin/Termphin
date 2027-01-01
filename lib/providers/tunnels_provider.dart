import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/ssh_profile.dart';
import '../models/tunnel.dart';
import '../services/ssh/tunnel_manager.dart';
import '../services/storage/tunnel_storage.dart';
import 'profiles_provider.dart';
import 'ssh_session_manager_provider.dart';

final tunnelStorageProvider = Provider<TunnelStorage>(
  (ref) => TunnelStorage(profiles: ref.watch(profileStorageProvider)),
);

/// Indirection so tests can supply their own manager.
final tunnelManagerProvider = Provider<TunnelManager>(
  (ref) => TunnelManager.instance,
);

/// Every saved tunnel, oldest first.
final tunnelsProvider = NotifierProvider<TunnelsNotifier, List<Tunnel>>(
  TunnelsNotifier.new,
);

class TunnelsNotifier extends Notifier<List<Tunnel>> {
  late TunnelStorage _storage;
  static const _uuid = Uuid();

  /// Completes once the saved tunnels have been read for the first time.
  Future<void> get loaded => _loaded;
  Future<void> _loaded = Future.value();

  @override
  List<Tunnel> build() {
    _storage = ref.watch(tunnelStorageProvider);
    final manager = ref.watch(tunnelManagerProvider);
    final profiles = ref.read(profilesProvider.notifier);
    manager.onReached = (profileId, host) =>
        unawaited(profiles.updateLastGoodHost(profileId, host));
    ref.onDispose(() => manager.onReached = null);
    ref.listen(profilesProvider, (previous, next) {
      if (_sameLists(previous ?? const [], next)) {
        _tellManager();
      } else {
        unawaited(load());
      }
    });
    _loaded = profiles.loaded.then((_) => load());
    return const [];
  }

  /// Whether the machines and the tunnels kept inside them are the same, so
  /// there is nothing for [TunnelStorage.reconcile] to carry over.
  static bool _sameLists(List<SshProfile> a, List<SshProfile> b) {
    Map<String, List<String>> lists(List<SshProfile> profiles) => {
      for (final profile in profiles)
        profile.id: [
          for (final rule in profile.portForwardings) '${rule.toJson()}',
        ],
    };
    final before = lists(a);
    final after = lists(b);
    return setEquals(before.keys.toSet(), after.keys.toSet()) &&
        before.entries.every((e) => listEquals(e.value, after[e.key]));
  }

  /// Reads the tunnels back from storage, with what an app that keeps them
  /// inside the machine changed there.
  Future<void> load() async {
    final machinesChanged = await _storage.reconcile();
    final tunnels = await _storage.loadTunnels();
    if (!ref.mounted) return;
    final same = listEquals(
      [for (final tunnel in state) tunnel.encode()],
      [for (final tunnel in tunnels) tunnel.encode()],
    );
    if (!same) state = tunnels;
    _tellManager();
    if (machinesChanged) {
      await ref.read(profilesProvider.notifier).loadProfiles();
    }
  }

  void _tellManager() => ref.read(tunnelManagerProvider).update([
    ...ref.read(sessionTunnelsProvider),
    ...state,
  ], ref.read(profilesProvider));

  String newId() => _uuid.v4();

  /// Saves [tunnel], in place of the one it was made from. One that was only
  /// there for its session leaves that list last, so it stays on throughout.
  Future<void> save(Tunnel tunnel) async {
    await _storage.put(tunnel);
    await load();
    if (ref.mounted) {
      ref.read(sessionTunnelsProvider.notifier).remove([tunnel.id]);
    }
  }

  /// Saves a tunnel of [sessionTunnelsProvider] as it is, filed with its
  /// machine.
  Future<void> keep(Tunnel tunnel) {
    final machine = ref
        .read(profilesProvider)
        .where((profile) => profile.id == tunnel.profileId)
        .firstOrNull;
    return save(
      tunnel.copyWith(
        group: machine?.group ?? tunnel.group,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> delete(Iterable<String> ids) async {
    ref.read(sessionTunnelsProvider.notifier).remove(ids);
    for (final id in ids) {
      await _storage.delete(id);
    }
    await load();
  }

  Future<void> moveToGroup(Iterable<String> ids, String group) async {
    final wanted = ids.toSet();
    for (final tunnel in await _storage.loadTunnels()) {
      if (!wanted.contains(tunnel.id)) continue;
      await _storage.put(
        tunnel.copyWith(group: group, updatedAt: DateTime.now()),
      );
    }
    await load();
  }

  /// Turns the tunnel on without a terminal, asking to sign in where the
  /// [machine] wants it.
  Future<void> turnOn(Tunnel tunnel, SshProfile machine) =>
      ref.read(tunnelManagerProvider).start(tunnel, machine);

  void turnOff(String tunnelId) =>
      ref.read(tunnelManagerProvider).stop(tunnelId);

  /// Turns on the tunnels that start with [machine], which a session has just
  /// connected to.
  Future<void> machineConnected(SshProfile machine) async {
    await _loaded;
    if (!ref.mounted) return;
    await ref.read(tunnelManagerProvider).machineConnected(machine, state);
  }
}

/// The tunnels made in an open session and not saved: they go when the last
/// session of their machine closes.
final sessionTunnelsProvider =
    NotifierProvider<SessionTunnelsNotifier, List<Tunnel>>(
      SessionTunnelsNotifier.new,
    );

class SessionTunnelsNotifier extends Notifier<List<Tunnel>> {
  @override
  List<Tunnel> build() {
    final sessions = ref.watch(sshSessionManagerProvider);
    void dropClosed() => remove([
      for (final tunnel in state)
        if (!sessions.holdsMachine(tunnel.profileId)) tunnel.id,
    ]);
    sessions.addListener(dropClosed);
    ref.onDispose(() => sessions.removeListener(dropClosed));
    return const [];
  }

  /// Adds [tunnel], in place of one with the same id.
  void put(Tunnel tunnel) => _set(
    state.any((other) => other.id == tunnel.id)
        ? [for (final other in state) other.id == tunnel.id ? tunnel : other]
        : [...state, tunnel],
  );

  void remove(Iterable<String> ids) {
    final kept = [
      for (final tunnel in state)
        if (!ids.contains(tunnel.id)) tunnel,
    ];
    if (kept.length != state.length) _set(kept);
  }

  void _set(List<Tunnel> tunnels) {
    state = tunnels;
    ref.read(tunnelsProvider.notifier)._tellManager();
  }
}

/// How the tunnel with this id is doing.
final tunnelReportProvider = NotifierProvider.autoDispose
    .family<TunnelReportNotifier, TunnelReport, String>(
      TunnelReportNotifier.new,
    );

/// Republishes [TunnelManager.reportOf].
class TunnelReportNotifier extends Notifier<TunnelReport> {
  TunnelReportNotifier(this._tunnelId);

  final String _tunnelId;

  @override
  TunnelReport build() {
    final manager = ref.watch(tunnelManagerProvider);
    void update() => state = manager.reportOf(_tunnelId);
    manager.addListener(update);
    ref.onDispose(() => manager.removeListener(update));
    return manager.reportOf(_tunnelId);
  }
}

/// The saved tunnels and those of the open sessions. One being saved is in
/// both for a moment and counts once.
final allTunnelsProvider = Provider<List<Tunnel>>((ref) {
  final saved = ref.watch(tunnelsProvider);
  final ids = {for (final tunnel in saved) tunnel.id};
  return [
    ...saved,
    for (final tunnel in ref.watch(sessionTunnelsProvider))
      if (!ids.contains(tunnel.id)) tunnel,
  ];
});

/// The tunnels that are on, whether up or on their way.
final tunnelsOnProvider = Provider.autoDispose<List<Tunnel>>(
  (ref) => [
    for (final tunnel in ref.watch(allTunnelsProvider))
      if (ref.watch(tunnelReportProvider(tunnel.id)).isOn) tunnel,
  ],
);

/// How many tunnels of the machine with this id are up.
final activeTunnelCountProvider = Provider.autoDispose.family<int, String>(
  (ref, profileId) => ref
      .watch(allTunnelsProvider)
      .where(
        (tunnel) =>
            tunnel.profileId == profileId &&
            ref.watch(tunnelReportProvider(tunnel.id)).status ==
                TunnelStatus.active,
      )
      .length,
);
