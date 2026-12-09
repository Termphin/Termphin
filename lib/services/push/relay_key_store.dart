import 'dart:async';

import '../gate/gate_client.dart';

/// A server holding a key to this account: what the lists of machines in
/// Termphin Pro show, and how a live status report finds its machine. Its
/// switches - [notify] for push, [live] for live status - are the account's,
/// read by the relay and the realtime backend on every push and report.
class RelayServer {
  const RelayServer({
    required this.keyId,
    required this.label,
    this.profileId,
    this.createdAt,
    this.lastSentAt,
    this.notify,
    this.live,
  });

  final String keyId;
  final String label;
  final String? profileId;
  final DateTime? createdAt;
  final DateTime? lastSentAt;

  /// Whether the machine's pushes go out; null for a key from before the
  /// switch existed, which the relay sends from - whether that machine
  /// really had notifications is its server's quiet flag, settled on its
  /// next connect ([PushService]).
  final bool? notify;

  /// Whether the machine shows its live status; null for a key from before
  /// the switch existed, which the realtime backend still takes reports
  /// for. Whether such a machine really has live status is settled by the
  /// device holding its presence key ([PushService]) and written back.
  final bool? live;
}

/// The account's relay keys: registering one, taking one away, and the list
/// of them.
abstract interface class RelayKeyStore {
  /// Registers key [id] for [uid]: its secret's hash, the [label] it is
  /// listed under, the machine it was made for and what it may do.
  Future<void> create(
    String id, {
    required String uid,
    required String secretHash,
    required String label,
    String? profileId,
    bool notify = true,
    bool live = false,
  });

  /// Switches what the machine of key [id] may do, at once: the switches
  /// given, leaving the other as it is.
  Future<void> setSwitches(String id, {bool? notify, bool? live});

  Future<void> delete(String id);

  /// The account's keys, newest first, again whenever they change.
  Stream<List<RelayServer>> list(String uid);

  /// The account's keys as the server has them now - never a cached copy,
  /// which may be stale or empty: what deciding to take a machine's setup
  /// away rests on. Throws when the server cannot be reached.
  Future<List<RelayServer>> current(String uid);
}

/// The fields [RelayKeyStore.setSwitches] writes: the switches given.
Map<String, bool> switchFields({bool? notify, bool? live}) => {
  'notify': ?notify,
  'live': ?live,
};

/// Newest first, the way the list is shown.
List<RelayServer> newestFirst(List<RelayServer> servers) => servers
  ..sort(
    (a, b) =>
        (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
  );

/// The account's relay keys on Termphin's server ([GateClient]). The list is
/// read when it is first listened to and again when this device or another
/// changes a key - another device's change is announced over the live
/// status connection ([GateSignals]) - never on a timer.
class GateRelayKeyStore implements RelayKeyStore {
  GateRelayKeyStore({GateClient? client, GateSignals? signals})
    : _client = client ?? GateClient.instance,
      _signals = signals ?? GateSignals.instance;

  final GateClient _client;
  final GateSignals _signals;

  @override
  Future<void> create(
    String id, {
    required String uid,
    required String secretHash,
    required String label,
    String? profileId,
    bool notify = true,
    bool live = false,
  }) async {
    await _client.call(
      'POST',
      '/servers',
      body: {
        'id': id,
        'secretHash': secretHash,
        'label': label,
        'profileId': ?profileId,
        'notify': notify,
        'live': live,
      },
    );
    _signals.local(GateScope.servers);
  }

  @override
  Future<void> setSwitches(String id, {bool? notify, bool? live}) async {
    final fields = switchFields(notify: notify, live: live);
    if (fields.isEmpty) return;
    await _client.call(
      'PATCH',
      '/servers/${Uri.encodeComponent(id)}',
      body: fields,
    );
    _signals.local(GateScope.servers);
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _client.call('DELETE', '/servers/${Uri.encodeComponent(id)}');
    } on GateException catch (error) {
      if (error.failure != GateFailure.notFound) rethrow;
    }
    _signals.local(GateScope.servers);
  }

  @override
  Future<List<RelayServer>> current(String uid) async {
    final body = await _client.call('GET', '/servers');
    final servers = body is Map ? body['servers'] : null;
    return newestFirst([
      if (servers is List)
        for (final server in servers)
          if (server is Map) ?serverFromJson(server),
    ]);
  }

  @override
  Stream<List<RelayServer>> list(String uid) =>
      gateList(() => current(uid), _signals.changes, GateScope.servers);
}

/// One relay key as the server lists it, or null when it names none.
RelayServer? serverFromJson(Map<Object?, Object?> json) {
  final id = json['id'];
  if (id is! String) return null;
  final label = json['label'];
  final profileId = json['profileId'];
  final notify = json['notify'];
  final live = json['live'];
  return RelayServer(
    keyId: id,
    label: label is String ? label : '',
    profileId: profileId is String && profileId.isNotEmpty ? profileId : null,
    createdAt: _time(json['createdAt']),
    lastSentAt: _time(json['lastSentAt']),
    notify: notify is bool ? notify : null,
    live: live is bool ? live : null,
  );
}

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
