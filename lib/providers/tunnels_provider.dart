import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/ssh_profile.dart';
import '../models/tunnel.dart';
import '../services/ssh/tunnel_manager.dart';
import '../services/storage/tunnel_storage.dart';
import 'profiles_provider.dart';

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
    ...state,
    ...ref.read(quickTunnelsProvider),
  ], ref.read(profilesProvider));

  String newId() => _uuid.v4();

  /// Saves [tunnel], in place of the one it was made from. One of a machine
  /// that is not saved itself is only kept until the app closes.
  Future<void> save(Tunnel tunnel) async {
    if (tunnel.profileId.startsWith(kQuickProfilePrefix)) {
      return ref.read(quickTunnelsProvider.notifier).put(tunnel);
    }
    await _storage.put(tunnel);
    await load();
  }

  Future<void> delete(Iterable<String> ids) async {
    ref.read(quickTunnelsProvider.notifier).remove(ids);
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

/// The tunnels made in the session of a quick connection, whose machine is
/// not saved either.
final quickTunnelsProvider =
    NotifierProvider<QuickTunnelsNotifier, List<Tunnel>>(
      QuickTunnelsNotifier.new,
    );

class QuickTunnelsNotifier extends Notifier<List<Tunnel>> {
  @override
  List<Tunnel> build() => const [];

  void put(Tunnel tunnel) => _set([
    for (final other in state)
      if (other.id != tunnel.id) other,
    tunnel,
  ]);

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

/// The saved tunnels that are on, whether up or on their way.
final tunnelsOnProvider = Provider.autoDispose<List<Tunnel>>(
  (ref) => [
    for (final tunnel in ref.watch(tunnelsProvider))
      if (ref.watch(tunnelReportProvider(tunnel.id)).isOn) tunnel,
  ],
);

/// How many tunnels of the machine with this id are up.
final activeTunnelCountProvider = Provider.autoDispose.family<int, String>(
  (ref, profileId) =>
      [...ref.watch(tunnelsProvider), ...ref.watch(quickTunnelsProvider)].where(
        (tunnel) {
          return tunnel.profileId == profileId &&
              ref.watch(tunnelReportProvider(tunnel.id)).status ==
                  TunnelStatus.active;
        },
      ).length,
);
