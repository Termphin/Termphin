import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/ssh_certificate.dart';
import '../services/ssh/ssh_certificate_details.dart';
import '../services/storage/certificate_storage.dart';

final certificateStorageProvider = Provider<CertificateStorage>(
  (ref) => CertificateStorage(),
);

final sshCertificatesProvider =
    AsyncNotifierProvider<SshCertificatesNotifier, List<SshCertificate>>(
      SshCertificatesNotifier.new,
    );

/// The certificates of one key, empty while they load.
final keyCertificatesProvider = Provider.family<List<SshCertificate>, String>(
  (ref, keyId) => [
    for (final certificate
        in ref.watch(sshCertificatesProvider).value ?? const <SshCertificate>[])
      if (certificate.keyId == keyId) certificate,
  ],
);

/// Every change is stored before the state is replaced with what is there.
class SshCertificatesNotifier extends AsyncNotifier<List<SshCertificate>> {
  CertificateStorage get _storage => ref.read(certificateStorageProvider);

  @override
  Future<List<SshCertificate>> build() => _storage.loadCertificates();

  /// Adds [details] to the key [keyId], in place of the one the same
  /// authority signed before.
  Future<void> add(String keyId, SshCertificateDetails details) async {
    await _storage.put(SshCertificate.forKey(keyId, details));
    await reload();
  }

  Future<void> remove(String id) async {
    await _storage.delete(id);
    await reload();
  }

  Future<void> reload() async {
    final certificates = await _storage.loadCertificates();
    if (!ref.mounted) return;
    state = AsyncData(certificates);
  }
}
