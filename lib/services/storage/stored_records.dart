import 'dart:convert';

import '../security/secret_cipher.dart';

/// The records of a stored list by their id, as they are on disk, with every
/// secret still sealed. An entry that does not decode is left out.
Map<String, Map<String, dynamic>> storedRecordsById(List<String>? stored) {
  final records = <String, Map<String, dynamic>>{};
  for (final raw in stored ?? const <String>[]) {
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      records[json['id'] as String] = json;
    } catch (_) {}
  }
  return records;
}

/// The ids of the records with a secret in one of [fields] that no longer
/// opens, because the key it was sealed with is gone. Sync must not take their
/// blank secrets for an edit.
///
/// Throws [MasterKeyRefused] when the key is only being withheld.
Future<Set<String>> recordsMissingSecrets(
  List<String>? stored,
  SecretCipher cipher, {
  required List<String> fields,
}) async {
  final missing = <String>{};
  for (final MapEntry(key: id, value: json) in storedRecordsById(
    stored,
  ).entries) {
    for (final field in fields) {
      final value = json[field];
      if (value is! String || !cipher.isSealed(value)) continue;
      if (await cipher.open(value, aad: '$id/$field') == null) missing.add(id);
    }
  }
  return missing;
}

/// [stored] with the secrets of record [id] that no longer open cleared. Sync
/// calls for it before it stores the account's copy of the record: left in
/// place they would be kept wherever that copy has no secret of its own, and
/// the record would look damaged for good.
Future<List<String>> withoutMissingSecrets(
  List<String>? stored,
  SecretCipher cipher, {
  required String id,
  required List<String> fields,
}) async {
  final cleaned = <String>[];
  for (final raw in stored ?? const <String>[]) {
    final json = storedRecordsById([raw])[id];
    if (json == null) {
      cleaned.add(raw);
      continue;
    }
    for (final field in fields) {
      final value = json[field];
      if (value is! String || !cipher.isSealed(value)) continue;
      if (await cipher.open(value, aad: '$id/$field') == null) json[field] = '';
    }
    cleaned.add(jsonEncode(json));
  }
  return cleaned;
}
