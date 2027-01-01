import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/port_forwarding_rule.dart';
import '../../models/ssh_profile.dart';
import '../../models/tunnel.dart';
import '../../utils/group_match.dart';
import 'profile_storage.dart';
import 'write_queue.dart';

/// The saved tunnels, oldest first.
///
/// Tunnels used to be a list inside each machine, and an app from then still
/// reads and edits only that. So the ones that start with their machine are
/// kept in both places, and [reconcile] carries a change from either to the
/// other. What the machine's list looked like is remembered on the device:
/// without it a rule that is there but has no tunnel could be a new one as
/// well as one deleted here.
class TunnelStorage {
  TunnelStorage({ProfileStorage? profiles})
    : _profiles = profiles ?? ProfileStorage();

  static const _tunnelsKey = 'tunnels_v1';
  static const _seenRulesKey = 'tunnel_rules_seen_v1';

  /// How many of a machine's past lists are remembered.
  static const _rememberedLists = 8;

  /// See [ProfileStorage] - shared across instances because the thing being
  /// serialised is the SharedPreferences key, not the object holding it.
  static final WriteQueue _writes = WriteQueue();

  final ProfileStorage _profiles;

  /// An entry that fails to decode is skipped, so the rest stay available.
  Future<List<Tunnel>> loadTunnels() async {
    final preferences = await SharedPreferences.getInstance();
    final tunnels = <Tunnel>[];
    for (final raw in preferences.getStringList(_tunnelsKey) ?? <String>[]) {
      try {
        tunnels.add(Tunnel.decode(raw));
      } catch (_) {}
    }
    return tunnels..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<void> saveTunnels(List<Tunnel> tunnels) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_tunnelsKey, [
      for (final tunnel in tunnels) tunnel.encode(),
    ]);
  }

  /// Adds [tunnel], in place of one with the same id.
  Future<void> put(Tunnel tunnel) => putAll([tunnel]);

  Future<void> delete(String id) => _writes.run(() async {
    final tunnels = await loadTunnels()
      ..removeWhere((tunnel) => tunnel.id == id);
    await saveTunnels(tunnels);
  });

  Future<void> putAll(Iterable<Tunnel> added) => _writes.run(() async {
    final byId = {
      for (final tunnel in await loadTunnels()) tunnel.id: tunnel,
      for (final tunnel in added) tunnel.id: tunnel,
    };
    await saveTunnels(byId.values.toList());
  });

  /// Moves the tunnels listed under [from] to [to], as a renamed or deleted
  /// group does with everything in it.
  Future<void> moveGroup(String from, String to) => _writes.run(() async {
    final tunnels = await loadTunnels();
    if (!tunnels.any((tunnel) => isSameGroup(tunnel.group, from))) return;
    await saveTunnels([
      for (final tunnel in tunnels)
        isSameGroup(tunnel.group, from) ? tunnel.copyWith(group: to) : tunnel,
    ]);
  });

  /// Drops the tunnels of a deleted machine, which lead nowhere without it.
  Future<void> forgetMachine(String profileId) => _writes.run(() async {
    final tunnels = await loadTunnels();
    if (tunnels.any((tunnel) => tunnel.profileId == profileId)) {
      await saveTunnels([
        for (final tunnel in tunnels)
          if (tunnel.profileId != profileId) tunnel,
      ]);
    }
    final seen = await _loadSeen();
    if (seen.remove(profileId) != null) await _saveSeen(seen);
  });

  /// Brings the tunnels and the machines' own lists in line with each other,
  /// and says whether a machine was changed by it.
  ///
  /// A machine's list that is not what it was last time was edited by an app
  /// that knows only that list: a rule new to it becomes a tunnel, an edited
  /// one edits its tunnel. One that is gone only stops starting with the
  /// machine - this device may simply be hearing of another's change in two
  /// halves, and a tunnel left over is easier to delete than to get back.
  ///
  /// A list the tunnels have since replaced is no edit. It comes from a device
  /// that saved something else about the machine before it heard of the change,
  /// and taking it over would undo that change everywhere.
  ///
  /// After that the tunnels decide what the list says.
  Future<bool> reconcile() => _writes.run(() async {
    final profiles = await _profiles.loadProfiles();
    final byId = {for (final tunnel in await loadTunnels()) tunnel.id: tunnel};
    final seen = await _loadSeen();
    final lists = <String, List<PortForwardingRule>>{};
    var tunnelsChanged = false;
    var seenChanged = false;

    for (final profile in profiles) {
      final past = seen[profile.id] ?? const [];
      final before = past.firstOrNull;
      final list = _encoded(profile.portForwardings);
      var edited = false;
      if (list != before && !past.contains(list)) {
        edited = _takeRules(profile, before, byId);
        tunnelsChanged = tunnelsChanged || edited;
      }
      final wanted = [
        for (final tunnel in byId.values)
          if (tunnel.profileId == profile.id && tunnel.startsWithMachine)
            tunnel.toRule(),
      ]..sort(_byAge);
      final after = _encoded(wanted);
      if (after != list) {
        lists[profile.id] = wanted;
      }
      if (after != before) {
        seen[profile.id] = [
          after,
          if (!edited)
            ...past.where((list) => list != after).take(_rememberedLists - 1),
        ];
        seenChanged = true;
      }
    }

    if (tunnelsChanged) await saveTunnels(byId.values.toList());
    if (lists.isNotEmpty) await _profiles.setPortForwardings(lists);
    if (seenChanged) await _saveSeen(seen);
    return lists.isNotEmpty;
  });

  /// Takes what changed in [profile]'s list since it was [before] into
  /// [byId], and says whether anything did.
  bool _takeRules(
    SshProfile profile,
    String? before,
    Map<String, Tunnel> byId,
  ) {
    final known = {
      if (before != null)
        for (final rule in jsonDecode(before) as List<dynamic>)
          (rule as Map<String, dynamic>)['id'] as String: jsonEncode(rule),
    };
    var changed = false;
    final present = <String>{};
    for (final rule in profile.portForwardings) {
      present.add(rule.id);
      if (known[rule.id] == jsonEncode(rule.toJson())) continue;
      final taken = byId[rule.id];
      final id = taken == null || taken.profileId == profile.id
          ? rule.id
          : '${profile.id}-${rule.id}';
      final existing = byId[id];
      final updated = existing == null
          ? Tunnel.fromRule(
              rule,
              profileId: profile.id,
              group: profile.group,
            ).copyWith(id: id)
          : existing.withRule(rule, updatedAt: profile.updatedAt);
      if (existing != null &&
          existing.startsWithMachine &&
          existing.sameRoute(updated) &&
          existing.name == updated.name) {
        continue;
      }
      byId[id] = updated;
      changed = true;
    }
    for (final id in known.keys) {
      final tunnel = byId[id];
      if (present.contains(id) ||
          tunnel == null ||
          tunnel.profileId != profile.id ||
          !tunnel.startsWithMachine) {
        continue;
      }
      byId[id] = tunnel.copyWith(
        startsWithMachine: false,
        updatedAt: profile.updatedAt,
      );
      changed = true;
    }
    return changed;
  }

  static String _encoded(List<PortForwardingRule> rules) => jsonEncode([
    for (final rule in [...rules]..sort(_byAge)) rule.toJson(),
  ]);

  /// Oldest first, and by id where two are as old: every device has to write
  /// the same list, or they would go on correcting each other.
  static int _byAge(PortForwardingRule a, PortForwardingRule b) {
    final byAge = a.createdAt.compareTo(b.createdAt);
    return byAge != 0 ? byAge : a.id.compareTo(b.id);
  }

  /// The lists of each machine, by its id: as it was last, then those the
  /// tunnels replaced, newest first.
  Future<Map<String, List<String>>> _loadSeen() async {
    final preferences = await SharedPreferences.getInstance();
    try {
      final raw = preferences.getString(_seenRulesKey);
      return raw == null
          ? {}
          : {
              for (final MapEntry(:key, :value)
                  in (jsonDecode(raw) as Map<String, dynamic>).entries)
                key: [...(value as List<dynamic>).cast<String>()],
            };
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveSeen(Map<String, List<String>> seen) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_seenRulesKey, jsonEncode(seen));
  }
}
