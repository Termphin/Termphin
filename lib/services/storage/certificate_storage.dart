import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/ssh_certificate.dart';
import 'write_queue.dart';

const _kCertificatesPrefsKey = 'ssh_certificates_v1';

/// The certificates of the keys in the key manager. Not sealed: a
/// certificate is as public as the key half it carries.
class CertificateStorage {
  /// See [ProfileStorage] - shared across instances because the thing being
  /// serialised is the SharedPreferences key, not the object holding it.
  static final WriteQueue _writes = WriteQueue();

  /// An entry that fails to decode is skipped, so the rest stay available.
  Future<List<SshCertificate>> loadCertificates() async {
    final prefs = await SharedPreferences.getInstance();
    final certificates = <SshCertificate>[];
    final rawList = prefs.getStringList(_kCertificatesPrefsKey) ?? [];
    for (final raw in rawList) {
      try {
        certificates.add(
          SshCertificate.fromJson(jsonDecode(raw) as Map<String, dynamic>),
        );
      } catch (_) {}
    }
    return certificates;
  }

  Future<List<SshCertificate>> certificatesOf(String keyId) async => [
    for (final certificate in await loadCertificates())
      if (certificate.keyId == keyId) certificate,
  ];

  /// Adds [certificate], in place of one with the same id.
  Future<void> put(SshCertificate certificate) => putAll([certificate]);

  Future<void> putAll(Iterable<SshCertificate> certificates) => _change((byId) {
    for (final certificate in certificates) {
      byId[certificate.id] = certificate;
    }
  });

  Future<void> delete(String id) => _change((byId) => byId.remove(id));

  /// Drops the certificates of a deleted key, which are good for no other.
  Future<void> forgetKey(String keyId) => _change(
    (byId) => byId.removeWhere((_, certificate) => certificate.keyId == keyId),
  );

  Future<void> _change(void Function(Map<String, SshCertificate> byId) edit) =>
      _writes.run(() async {
        final byId = {
          for (final certificate in await loadCertificates())
            certificate.id: certificate,
        };
        edit(byId);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList(_kCertificatesPrefsKey, [
          for (final certificate in byId.values)
            jsonEncode(certificate.toJson()),
        ]);
      });
}
