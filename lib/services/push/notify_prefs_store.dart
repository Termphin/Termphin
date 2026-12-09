import 'dart:async';

import '../gate/gate_client.dart';

/// How many of the account's devices the relay reaches: the ones that
/// registered most lately. The list shows no more than that, so it never
/// offers a switch for a device the relay would skip anyway.
const kRelayMaxDevices = 10;

/// The longest name a device may be given, as the security rules allow.
const kNotifyDeviceNameMax = 40;

/// What a phone or tablet is, for its icon and the name it is listed under.
/// A computer is never one: only phones and tablets get pushes.
enum NotifyDeviceKind { phone, tablet }

/// One phone or tablet the relay can reach: its registration in
/// `users/{uid}/devices/{id}` and, when it has one, its own settings in
/// `users/{uid}/notifyPrefs/{id}` - whether it gets notifications, and what
/// kind of device it is. Any of the account's devices, a computer too, can
/// switch it; the relay reads it on every push, so a change counts at once.
class NotifyDestination {
  const NotifyDestination({
    required this.id,
    required this.platform,
    this.kind,
    this.enabled = true,
    this.hasPrefs = false,
    this.registeredAt,
    this.name,
  });

  /// The device's install id.
  final String id;

  /// `android` or `ios`, as the device registered.
  final String platform;

  /// Null for a device whose app predates per-device settings.
  final NotifyDeviceKind? kind;

  final bool enabled;

  /// Whether the settings document exists; without it the device follows
  /// the account's settings and gets everything.
  final bool hasPrefs;

  /// When the device last registered its token.
  final DateTime? registeredAt;

  /// The name the user gave it, listed instead of its kind and platform;
  /// null until they do.
  final String? name;

  /// The list in the order the relay picks devices: latest registration
  /// first, at most [kRelayMaxDevices].
  static List<NotifyDestination> listed(Iterable<NotifyDestination> all) =>
      (all.toList()..sort(
            (a, b) => (b.registeredAt ?? DateTime(0)).compareTo(
              a.registeredAt ?? DateTime(0),
            ),
          ))
          .take(kRelayMaxDevices)
          .toList();
}

NotifyDeviceKind? _kind(Object? name) => switch (name) {
  'phone' => NotifyDeviceKind.phone,
  'tablet' => NotifyDeviceKind.tablet,
  _ => null,
};

/// The account's phones and tablets and their notification settings.
abstract interface class NotifyPrefsStore {
  /// The account's devices with their settings, again whenever they change.
  Stream<List<NotifyDestination>> list(String uid);

  /// Records what device [id] is - its own call, on registering - and
  /// gives it a settings document switched on when it has none. Leaves an
  /// existing document's switch alone, so a device switched off from
  /// elsewhere stays off when its token is refreshed.
  Future<void> describe(String uid, String id, NotifyDeviceKind kind);

  /// Switches [destination] on or off: whether it gets notifications.
  Future<void> setEnabled(
    String uid,
    NotifyDestination destination,
    bool enabled,
  );

  /// Gives [destination] its own [name], or takes it away with null, so it
  /// is listed by its kind and platform again.
  Future<void> setName(String uid, NotifyDestination destination, String? name);
}

/// [name] as stored: trimmed, null when nothing is left of it.
String? cleanDeviceName(String? name) {
  final trimmed = name?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}

/// The account's devices and their settings on Termphin's server
/// ([GateClient]), listed as the relay picks them. The list is read when it
/// is first listened to and again when a device changes - announced over
/// the live status connection ([GateSignals]) - never on a timer.
class GateNotifyPrefsStore implements NotifyPrefsStore {
  GateNotifyPrefsStore({GateClient? client, GateSignals? signals})
    : _client = client ?? GateClient.instance,
      _signals = signals ?? GateSignals.instance;

  final GateClient _client;
  final GateSignals _signals;

  /// The account's devices with their settings now.
  Future<List<NotifyDestination>> fetch() async {
    final body = await _client.call('GET', '/devices');
    final devices = body is Map ? body['devices'] : null;
    return NotifyDestination.listed([
      if (devices is List)
        for (final device in devices)
          if (device is Map) ?destinationFromJson(device),
    ]);
  }

  Future<void> _change(String id, Map<String, Object?> change) async {
    await _client.call(
      'PATCH',
      '/devices/${Uri.encodeComponent(id)}/prefs',
      body: change,
    );
    _signals.local(GateScope.devices);
  }

  @override
  Stream<List<NotifyDestination>> list(String uid) =>
      gateList(fetch, _signals.changes, GateScope.devices);

  @override
  Future<void> describe(String uid, String id, NotifyDeviceKind kind) =>
      _change(id, {'kind': kind.name});

  @override
  Future<void> setEnabled(
    String uid,
    NotifyDestination destination,
    bool enabled,
  ) => _change(destination.id, {'enabled': enabled});

  @override
  Future<void> setName(
    String uid,
    NotifyDestination destination,
    String? name,
  ) => _change(destination.id, {'name': cleanDeviceName(name) ?? ''});
}

/// One device as the server lists it, or null when it names none.
NotifyDestination? destinationFromJson(Map<Object?, Object?> json) {
  final id = json['id'];
  if (id is! String) return null;
  final platform = json['platform'];
  final updatedAt = json['updatedAt'];
  final name = json['name'];
  return NotifyDestination(
    id: id,
    platform: platform is String ? platform : '',
    registeredAt: updatedAt is String ? DateTime.tryParse(updatedAt) : null,
    kind: _kind(json['kind']),
    enabled: json['enabled'] != false,
    hasPrefs: json['hasPrefs'] == true,
    name: cleanDeviceName(name is String ? name : null),
  );
}
