import '../services/ssh/ssh_certificate_details.dart';

/// A certificate for a key in the key manager: the key's public half signed
/// by an authority the servers trust, so they let it in without knowing it.
///
/// Kept apart from the key's own record. An app from before certificates
/// would drop a field it does not know the next time it saved the key, and
/// sync would carry that loss to every device.
class SshCertificate {
  SshCertificate({
    required this.id,
    required this.keyId,
    required this.line,
    required this.updatedAt,
  });

  /// [details] as the certificate of the key [keyId], added now.
  ///
  /// The id is made of the key and the authority, so a renewed certificate
  /// takes the place of the one before it, on every device, while one from
  /// another authority stands beside it.
  factory SshCertificate.forKey(String keyId, SshCertificateDetails details) =>
      SshCertificate(
        id: '$keyId:${details.authority}',
        keyId: keyId,
        line: details.line,
        updatedAt: DateTime.now().toUtc(),
      );

  factory SshCertificate.fromJson(Map<String, dynamic> json) => SshCertificate(
    id: json['id'] as String,
    keyId: json['keyId'] as String,
    line: json['certificate'] as String,
    updatedAt:
        DateTime.tryParse('${json['updatedAt']}') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
  );

  final String id;
  final String keyId;

  /// The text of its `*-cert.pub`. Public: it opens nothing without the key.
  final String line;
  final DateTime updatedAt;

  /// Null for one this version cannot read, which is kept all the same: it
  /// may have come from a newer one.
  late final SshCertificateDetails? details = SshCertificateDetails.tryParse(
    line,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'keyId': keyId,
    'certificate': line,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };
}

/// The certificate that says most about where its key stands: of those that
/// can be read, the one that lasts longest.
SshCertificateDetails? longestCertificate(
  Iterable<SshCertificate> certificates,
) {
  SshCertificateDetails? longest;
  for (final certificate in certificates) {
    final details = certificate.details;
    if (details == null) continue;
    final before = details.validBefore;
    if (before == null) return details;
    if (longest == null || before.isAfter(longest.validBefore!)) {
      longest = details;
    }
  }
  return longest;
}
