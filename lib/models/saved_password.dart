import 'package:uuid/uuid.dart';

import '../services/storage/group_storage.dart';

const _uuid = Uuid();

/// A name and a secret the user keeps on this device, so a password prompt
/// can be answered without typing it.
///
/// [profileIds] are the machines this password is the default for. The
/// secret is sealed at rest by `PasswordStorage`; it is plain text only in
/// memory and in a backup the user chose to write with passwords included.
class SavedPassword {
  SavedPassword({
    required this.id,
    required this.name,
    required this.secret,
    required this.createdAt,
    DateTime? updatedAt,
    this.profileIds = const [],
    this.group = GroupStorage.defaultGroup,
  }) : updatedAt = updatedAt ?? createdAt;

  final String id;
  final String name;
  final String secret;
  final List<String> profileIds;

  /// The group it is listed under among the keys.
  final String group;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// A new password with a fresh id, created and last changed now.
  factory SavedPassword.create({
    required String name,
    required String secret,
    List<String> profileIds = const [],
    String group = GroupStorage.defaultGroup,
  }) {
    final now = DateTime.now().toUtc();
    return SavedPassword(
      id: _uuid.v4(),
      name: name,
      secret: secret,
      profileIds: profileIds,
      group: group,
      createdAt: now,
      updatedAt: now,
    );
  }

  SavedPassword copyWith({
    String? name,
    String? secret,
    List<String>? profileIds,
    String? group,
    DateTime? updatedAt,
  }) {
    return SavedPassword(
      id: id,
      name: name ?? this.name,
      secret: secret ?? this.secret,
      profileIds: profileIds ?? this.profileIds,
      group: group ?? this.group,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'secret': secret,
      'profileIds': profileIds,
      'group': group,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  /// Tolerates a record without [profileIds] or dates: a missing
  /// `updatedAt` reads as `createdAt`, and a missing `createdAt` as the
  /// `updatedAt`, so an older or hand-edited backup still loads.
  factory SavedPassword.fromJson(Map<String, dynamic> json) {
    final updatedAt = _date(json['updatedAt']);
    final createdAt =
        _date(json['createdAt']) ??
        updatedAt ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return SavedPassword(
      id: json['id'] as String,
      name: json['name'] as String,
      secret: json['secret'] as String,
      profileIds:
          (json['profileIds'] as List<dynamic>?)?.cast<String>() ?? const [],
      group: json['group'] as String? ?? GroupStorage.defaultGroup,
      createdAt: createdAt,
      updatedAt: updatedAt ?? createdAt,
    );
  }

  static DateTime? _date(Object? raw) =>
      raw is String ? DateTime.tryParse(raw) : null;
}
