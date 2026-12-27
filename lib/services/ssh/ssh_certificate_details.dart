import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Why a text cannot be added as a certificate, in terms the UI can act on.
enum CertificateProblem {
  /// Not a certificate at all, or a damaged one.
  unreadable,

  /// A private key, which goes in as a key.
  privateKey,

  /// A plain public key: the half that gets signed, not the signed one.
  publicKey,

  /// A server's certificate rather than a user's.
  hostCertificate,

  /// Of a key type Termphin cannot sign in with.
  unsupportedKey,
}

class CertificateFormatException implements Exception {
  const CertificateFormatException(this.problem);

  final CertificateProblem problem;

  @override
  String toString() => 'CertificateFormatException: ${problem.name}';
}

/// Where a certificate stands against the clock.
enum CertificateValidity { notYet, valid, expiringSoon, expired }

/// What an OpenSSH user certificate says about itself (`PROTOCOL.certkeys`),
/// read from the one line `ssh-keygen -s` writes to `*-cert.pub`.
///
/// Read here rather than with dartssh2, which checks a certificate against a
/// private key but keeps its own reading of the fields to itself. Nothing is
/// verified beyond the layout: the server is what trusts the signature.
class SshCertificateDetails {
  const SshCertificateDetails._({
    required this.line,
    required this.name,
    required this.principals,
    required this.publicKey,
    required this.authority,
    required this.validAfter,
    required this.validBefore,
  });

  static const _suffix = '-cert-v01@openssh.com';
  static const _userCertificate = 1;

  /// How many fields the public key takes in each type.
  static const _keyFields = {
    'ssh-ed25519': 1,
    'ssh-rsa': 2,
    'ecdsa-sha2-nistp256': 2,
    'ecdsa-sha2-nistp384': 2,
    'ecdsa-sha2-nistp521': 2,
  };

  /// The longest a "days left" can be a warning, whatever the lifetime.
  static const _longestWarning = Duration(days: 14);

  /// The certificate as text, on one line, without what surrounded it.
  final String line;

  /// The key id the authority wrote in, for its own logs.
  final String name;

  /// Who it may sign in as. Usually usernames, but a server can map them to
  /// others (`AuthorizedPrincipalsFile`). Empty means anyone.
  final List<String> principals;

  /// The certified key as the base64 blob of its public half, the middle of
  /// an OpenSSH public key line.
  final String publicKey;

  /// The fingerprint of the authority that signed it.
  final String authority;

  /// Null when it has been valid forever.
  final DateTime? validAfter;

  /// Null when it never expires.
  final DateTime? validBefore;

  /// Reads the certificate in [text], which may carry blank lines around it.
  ///
  /// Throws [CertificateFormatException].
  factory SshCertificateDetails.parse(String text) {
    final trimmed = text.trim();
    if (trimmed.contains('PRIVATE KEY-----')) {
      throw const CertificateFormatException(CertificateProblem.privateKey);
    }
    final fields = trimmed.split(RegExp(r'\s+'));
    if (_keyFields.containsKey(fields.first)) {
      throw const CertificateFormatException(CertificateProblem.publicKey);
    }
    if (fields.length < 2 || !fields.first.endsWith(_suffix)) {
      throw const CertificateFormatException(CertificateProblem.unreadable);
    }
    final keyType = fields.first.substring(
      0,
      fields.first.length - _suffix.length,
    );
    final keyFields = _keyFields[keyType];
    if (keyFields == null) {
      throw const CertificateFormatException(CertificateProblem.unsupportedKey);
    }
    try {
      final reader = _Reader(base64.decode(fields[1]));
      if (reader.text() != fields.first) throw const FormatException();
      reader.bytes();
      final key = BytesBuilder()..add(_field(utf8.encode(keyType)));
      for (var i = 0; i < keyFields; i++) {
        key.add(_field(reader.bytes()));
      }
      reader.uint64();
      final kind = reader.uint32();
      final name = reader.text();
      final names = _Reader(reader.bytes());
      final principals = <String>[];
      while (!names.isDone) {
        principals.add(names.text());
      }
      final after = reader.uint64();
      final before = reader.uint64();
      reader
        ..bytes()
        ..bytes()
        ..bytes();
      final authority = reader.bytes();
      reader.bytes();
      if (!reader.isDone) throw const FormatException();
      if (kind != _userCertificate) {
        throw const CertificateFormatException(
          CertificateProblem.hostCertificate,
        );
      }
      return SshCertificateDetails._(
        line: fields.join(' '),
        name: name,
        principals: List.unmodifiable(principals),
        publicKey: base64.encode(key.takeBytes()),
        authority: base64
            .encode(sha256.convert(authority).bytes)
            .replaceAll('=', ''),
        validAfter: after == 0 ? null : _time(after),
        validBefore: _time(before),
      );
    } on FormatException {
      throw const CertificateFormatException(CertificateProblem.unreadable);
    }
  }

  static SshCertificateDetails? tryParse(String text) {
    try {
      return SshCertificateDetails.parse(text);
    } on CertificateFormatException {
      return null;
    }
  }

  /// Whether this certifies the key of [publicKeyOpenSSH], a public key line.
  bool certifies(String publicKeyOpenSSH) {
    final fields = publicKeyOpenSSH.trim().split(RegExp(r'\s+'));
    return fields.length >= 2 && fields[1] == publicKey;
  }

  CertificateValidity validityAt(DateTime now) {
    final after = validAfter;
    if (after != null && now.isBefore(after)) return CertificateValidity.notYet;
    final before = validBefore;
    if (before == null) return CertificateValidity.valid;
    if (!now.isBefore(before)) return CertificateValidity.expired;
    return before.difference(now) < _warning
        ? CertificateValidity.expiringSoon
        : CertificateValidity.valid;
  }

  /// The last fifth of its lifetime, so one good for eight hours does not
  /// spend its whole life as a warning.
  Duration get _warning {
    final after = validAfter;
    final before = validBefore;
    if (after == null || before == null) return _longestWarning;
    final fifth = before.difference(after) ~/ 5;
    return fifth < _longestWarning ? fifth : _longestWarning;
  }

  /// Seconds since 1970, or null past what a date can hold: "forever" is
  /// every bit set, which reads as a negative number here.
  static DateTime? _time(int seconds) =>
      seconds < 0 || seconds > 8640000000000 - 1
      ? null
      : DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);

  static Uint8List _field(List<int> value) {
    final field = Uint8List(4 + value.length);
    ByteData.sublistView(field).setUint32(0, value.length);
    field.setAll(4, value);
    return field;
  }
}

/// The SSH wire format: big-endian integers and length-prefixed strings.
class _Reader {
  _Reader(this._data) : _view = ByteData.sublistView(_data);

  final Uint8List _data;
  final ByteData _view;
  int _at = 0;

  bool get isDone => _at == _data.length;

  int _take(int length) {
    if (length < 0 || length > _data.length - _at) {
      throw const FormatException();
    }
    final start = _at;
    _at += length;
    return start;
  }

  int uint32() => _view.getUint32(_take(4));

  int uint64() => _view.getInt64(_take(8));

  Uint8List bytes() {
    final length = uint32();
    final start = _take(length);
    return Uint8List.sublistView(_data, start, start + length);
  }

  String text() => utf8.decode(bytes());
}
