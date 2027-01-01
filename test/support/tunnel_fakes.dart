import 'package:flutter/foundation.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/models/tunnel.dart';
import 'package:termphin/services/ssh/tunnel_manager.dart';

/// Turns tunnels on and off without a port or a connection. [answers] is what
/// comes of turning one on, up by default.
class FakeTunnelManager extends ChangeNotifier implements TunnelManager {
  final Map<String, TunnelReport> _reports = {};
  final Map<String, TunnelReport> answers = {};

  /// The ids turned on and off, in order, as `+id` and `-id`.
  final List<String> calls = [];
  List<Tunnel> known = const [];

  void report(String tunnelId, TunnelReport report) {
    _reports[tunnelId] = report;
    notifyListeners();
  }

  @override
  void Function(String profileId, String host)? onReached;

  @override
  TunnelReport reportOf(String tunnelId) =>
      _reports[tunnelId] ?? TunnelReport.idle;

  @override
  Future<void> start(Tunnel tunnel, SshProfile profile) async {
    calls.add('+${tunnel.id}');
    report(
      tunnel.id,
      answers[tunnel.id] ?? const TunnelReport(TunnelStatus.active),
    );
  }

  @override
  void stop(String tunnelId) {
    calls.add('-$tunnelId');
    report(tunnelId, TunnelReport.idle);
  }

  @override
  void update(Iterable<Tunnel> tunnels, Iterable<SshProfile> profiles) =>
      known = [...tunnels];

  @override
  Future<void> machineConnected(
    SshProfile profile,
    Iterable<Tunnel> tunnels,
  ) async {
    for (final tunnel in tunnels) {
      if (tunnel.profileId == profile.id && tunnel.startsWithMachine) {
        await start(tunnel, profile);
      }
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
