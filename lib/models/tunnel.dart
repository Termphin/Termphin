import 'dart:convert';

import '../services/storage/group_storage.dart';
import 'port_forwarding_rule.dart';

/// How the web page behind a tunnel is served.
enum TunnelPage { http, https }

/// How a tunnel is doing. [waiting] is one that was up and lost its
/// connection: it comes back by itself.
enum TunnelStatus { idle, starting, active, waiting, error }

/// How a service on [port] is likely served as a web page, null when it is
/// more likely something else.
TunnelPage? likelyPageOn(int port) => switch (port) {
  443 || 8443 || 8006 || 9443 || 10000 => TunnelPage.https,
  80 ||
  3000 ||
  3001 ||
  5000 ||
  5173 ||
  5601 ||
  9000 ||
  9090 ||
  19999 ||
  32400 => TunnelPage.http,
  >= 8000 && < 9000 => TunnelPage.http,
  _ => null,
};

/// A saved tunnel: a port that is opened on one side of a machine's
/// connection and comes out on the other.
///
/// A record of its own rather than a list inside the machine, so it can be
/// filed in a group and turned on without a terminal. The ones that start
/// with the machine are also written into [SshProfile.portForwardings], where
/// an app from before this looks for them; see `TunnelStorage`.
class Tunnel {
  Tunnel({
    required this.id,
    required this.profileId,
    required this.type,
    required this.localPort,
    required this.remotePort,
    this.remoteHost = 'localhost',
    this.localHost = 'localhost',
    this.name,
    this.group = GroupStorage.defaultGroup,
    this.page,
    this.startsWithMachine = false,
    required this.createdAt,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? createdAt;

  /// The tunnel an app from before tunnels had their own place kept as [rule]
  /// on a machine. Built from nothing but what every device has, times
  /// included, so two devices doing it end up with the same record.
  factory Tunnel.fromRule(
    PortForwardingRule rule, {
    required String profileId,
    required String group,
  }) => Tunnel(
    id: rule.id,
    profileId: profileId,
    type: rule.type,
    localPort: rule.localPort,
    remoteHost: rule.remoteHost,
    remotePort: rule.remotePort,
    localHost: rule.localHost,
    name: rule.name,
    group: group,
    page: rule.type == ForwardType.local ? likelyPageOn(rule.remotePort) : null,
    startsWithMachine: true,
    createdAt: rule.createdAt,
  );

  final String id;

  /// The machine whose connection carries it.
  final String profileId;

  /// Which side the port is opened on: this device's for [ForwardType.local].
  final ForwardType type;
  final int localPort;
  final String remoteHost;
  final int remotePort;
  final String localHost;
  final String? name;
  final String group;

  /// Set when what comes out here is a web page Termphin can open.
  final TunnelPage? page;

  /// Whether connecting to the machine turns it on.
  final bool startsWithMachine;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isLocal => type == ForwardType.local;

  /// The port that is opened, on whichever side that is.
  int get listenPort => isLocal ? localPort : remotePort;

  /// Where what comes to [listenPort] goes.
  String get target =>
      isLocal ? '$remoteHost:$remotePort' : '$localHost:$localPort';

  String get displayName => name ?? '$listenPort → $target';

  /// The address of its web page on this device, null when it has none.
  Uri? get pageUrl => switch (page) {
    final page? when isLocal => Uri(
      scheme: page.name,
      host: 'localhost',
      port: localPort,
      path: '/',
    ),
    _ => null,
  };

  /// Whether [other] opens the same port to the same place over the same
  /// machine, so one that is up does not have to be opened again.
  bool sameRoute(Tunnel other) =>
      profileId == other.profileId &&
      type == other.type &&
      localPort == other.localPort &&
      remoteHost == other.remoteHost &&
      remotePort == other.remotePort &&
      localHost == other.localHost;

  /// This tunnel as the machine keeps it for apps that know no other.
  PortForwardingRule toRule() => PortForwardingRule(
    id: id,
    type: type,
    localPort: localPort,
    remoteHost: remoteHost,
    remotePort: remotePort,
    localHost: localHost,
    name: name,
    createdAt: createdAt,
  );

  /// This tunnel with what [rule] says about it, for a change made by an app
  /// that edits only the rule.
  Tunnel withRule(PortForwardingRule rule, {required DateTime updatedAt}) =>
      Tunnel(
        id: id,
        profileId: profileId,
        type: rule.type,
        localPort: rule.localPort,
        remoteHost: rule.remoteHost,
        remotePort: rule.remotePort,
        localHost: rule.localHost,
        name: rule.name,
        group: group,
        page: rule.type == ForwardType.local ? page : null,
        startsWithMachine: true,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  Tunnel copyWith({
    String? id,
    String? name,
    String? group,
    bool? startsWithMachine,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => Tunnel(
    id: id ?? this.id,
    profileId: profileId,
    type: type,
    localPort: localPort,
    remoteHost: remoteHost,
    remotePort: remotePort,
    localHost: localHost,
    name: name ?? this.name,
    group: group ?? this.group,
    page: page,
    startsWithMachine: startsWithMachine ?? this.startsWithMachine,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'profileId': profileId,
    'type': type.name,
    'localPort': localPort,
    'remoteHost': remoteHost,
    'remotePort': remotePort,
    'localHost': localHost,
    'name': name,
    'group': group,
    'page': page?.name,
    'startsWithMachine': startsWithMachine,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory Tunnel.fromJson(Map<String, dynamic> json) {
    final createdAt = DateTime.parse(json['createdAt'] as String);
    return Tunnel(
      id: json['id'] as String,
      profileId: json['profileId'] as String,
      type: ForwardType.values.byName(json['type'] as String),
      localPort: (json['localPort'] as num).toInt(),
      remoteHost: json['remoteHost'] as String? ?? 'localhost',
      remotePort: (json['remotePort'] as num).toInt(),
      localHost: json['localHost'] as String? ?? 'localhost',
      name: json['name'] as String?,
      group: json['group'] as String? ?? GroupStorage.defaultGroup,
      page: TunnelPage.values.asNameMap()[json['page']],
      startsWithMachine: json['startsWithMachine'] as bool? ?? false,
      createdAt: createdAt,
      updatedAt: json['updatedAt'] == null
          ? createdAt
          : DateTime.parse(json['updatedAt'] as String),
    );
  }

  String encode() => jsonEncode(toJson());

  static Tunnel decode(String raw) =>
      Tunnel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
