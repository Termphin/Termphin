import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/asn1.dart';
import 'package:pointycastle/export.dart';
import 'package:termphin/models/port_forwarding_rule.dart';
import 'package:termphin/models/profile_group.dart';
import 'package:termphin/models/snippet.dart';
import 'package:termphin/models/ssh_key.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/models/tunnel.dart';

SshProfile profileFixture({
  String id = 'profile-1',
  String name = 'Production',
  String host = 'example.com',
  int port = 22,
  String username = 'deploy',
  AuthMethod authMethod = AuthMethod.password,
  String? password = 'secret',
  String? savedPasswordId,
  String? privateKey,
  String? passphrase,
  String? sshKeyId,
  DateTime? createdAt,
  DateTime? updatedAt,
  DateTime? lastConnectedAt,
  List<PortForwardingRule> portForwardings = const [],
  String group = 'General',
  String? iconName = 'desktop',
  String? colorHex = '4DA3FF',
  List<String> fallbackHosts = const [],
  String? lastGoodHost,
  bool mainHostFirst = true,
  String? jumpHostProfileId,
}) {
  final created = createdAt ?? DateTime.utc(2026, 1, 2, 3, 4, 5);
  return SshProfile(
    id: id,
    name: name,
    host: host,
    port: port,
    username: username,
    authMethod: authMethod,
    password: password,
    savedPasswordId: savedPasswordId,
    privateKey: privateKey,
    passphrase: passphrase,
    sshKeyId: sshKeyId,
    createdAt: created,
    updatedAt: updatedAt,
    lastConnectedAt: lastConnectedAt,
    portForwardings: portForwardings,
    group: group,
    iconName: iconName,
    colorHex: colorHex,
    fallbackHosts: fallbackHosts,
    lastGoodHost: lastGoodHost,
    mainHostFirst: mainHostFirst,
    jumpHostProfileId: jumpHostProfileId,
  );
}

PortForwardingRule forwardingRuleFixture({
  String id = 'tunnel-1',
  String? name = 'Database',
  ForwardType type = ForwardType.local,
  int localPort = 5432,
  String remoteHost = 'db.internal',
  int remotePort = 5432,
  String localHost = 'localhost',
  DateTime? createdAt,
}) {
  return PortForwardingRule(
    id: id,
    name: name,
    type: type,
    localPort: localPort,
    remoteHost: remoteHost,
    remotePort: remotePort,
    localHost: localHost,
    createdAt: createdAt ?? DateTime.utc(2026, 2, 3),
  );
}

Tunnel tunnelFixture({
  String id = 'grafana',
  String profileId = 'profile-1',
  String? name = 'Grafana',
  ForwardType type = ForwardType.local,
  int localPort = 3000,
  String remoteHost = 'localhost',
  int remotePort = 3000,
  String localHost = 'localhost',
  String group = 'General',
  TunnelPage? page = TunnelPage.http,
  bool startsWithMachine = false,
  DateTime? createdAt,
}) {
  return Tunnel(
    id: id,
    profileId: profileId,
    name: name,
    type: type,
    localPort: localPort,
    remoteHost: remoteHost,
    remotePort: remotePort,
    localHost: localHost,
    group: group,
    page: page,
    startsWithMachine: startsWithMachine,
    createdAt: createdAt ?? DateTime.utc(2026, 2, 3),
  );
}

SshKey sshKeyFixture({
  String id = 'key-1',
  String name = 'Laptop',
  SshKeyType keyType = SshKeyType.ed25519,
  String privateKeyPem = 'private-pem',
  String publicKeyOpenSSH = 'ssh-ed25519 AAAA laptop',
  String group = 'General',
  DateTime? createdAt,
  DateTime? updatedAt,
}) {
  return SshKey(
    id: id,
    name: name,
    keyType: keyType,
    privateKeyPem: privateKeyPem,
    publicKeyOpenSSH: publicKeyOpenSSH,
    group: group,
    createdAt: createdAt ?? DateTime.utc(2026, 3, 4),
    updatedAt: updatedAt,
  );
}

Snippet snippetFixture({
  String id = 'snippet-1',
  String name = 'Check uptime',
  String command = 'uptime',
  String group = 'General',
  Map<String, String> defaults = const {},
  DateTime? createdAt,
  DateTime? updatedAt,
}) {
  return Snippet(
    id: id,
    name: name,
    command: command,
    group: group,
    defaults: defaults,
    createdAt: createdAt ?? DateTime.utc(2026, 1, 1),
    updatedAt: updatedAt,
  );
}

ProfileGroup groupFixture({String name = 'General', String? colorHex}) {
  return ProfileGroup(name: name, colorHex: colorHex);
}

/// An ed25519 key generated for tests with `ssh-keygen -N test-pass-123`. It
/// guards nothing: it exists so the encrypted-import path has something real
/// to parse, which no synthetic string can stand in for.
const encryptedEd25519Passphrase = 'test-pass-123';

const encryptedEd25519PublicBlob =
    'AAAAC3NzaC1lZDI1NTE5AAAAIFC+08NCfD76vuiRG3+oOcQe+yyA6zEVrqAnOLUKunMd';

const encryptedEd25519Pem = '''
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAACmFlczI1Ni1jdHIAAAAGYmNyeXB0AAAAGAAAABA5ws1rBh
pKNgqqmTDWjKjXAAAAGAAAAAEAAAAzAAAAC3NzaC1lZDI1NTE5AAAAIFC+08NCfD76vuiR
G3+oOcQe+yyA6zEVrqAnOLUKunMdAAAAoBHvmaK8ro//+fYd0Yco/p0wNPZgw/9BLBE66n
/s0MRu62NMVxtczapZIAFe2yjT2UxrRQQRCIBCz+im2MfD6NkYSE2pyKFVDkt/pyWB+Y/n
3EMnFd3IJ8LNwIfWqtXlqm625y62t+rSUvvmzQ2jLrFKb5fLyjRa+rEvHUi91yo2Fz9cRF
eEM1Hw0ECozYL2yVBSQuYpTKgZYE/F1hytnnk=
-----END OPENSSH PRIVATE KEY-----''';

/// The same, without a passphrase, so a test can tell the two apart.
const unencryptedEd25519Pem = '''
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAABAAAAMwAAAAtzc2gtZW
QyNTUxOQAAACBXDEJuVU/FpYJ5+PeEN43ylcHfeDpakd7oVmox/t/K3AAAAJgIo0g/CKNI
PwAAAAtzc2gtZWQyNTUxOQAAACBXDEJuVU/FpYJ5+PeEN43ylcHfeDpakd7oVmox/t/K3A
AAAEA3r0PfTGCODYgxxsXFDfkDttsy5Welqp6fgsLaCCsxAFcMQm5VT8Wlgnn494Q3jfKV
wd94OlqR3uhWajH+38rcAAAAE3Rlcm1waGluLXRlc3QtcGxhaW4BAg==
-----END OPENSSH PRIVATE KEY-----''';

/// A new RSA key in the PEM format from before OpenSSH had its own, locked
/// with [passphrase]. It has no checksum, so a wrong passphrase only makes
/// nonsense. Made on the spot, the same on every run.
String lockedRsaPem(String passphrase) {
  final random = FortunaRandom()
    ..seed(KeyParameter(Uint8List.fromList(List.generate(32, (i) => i))));
  final generator = RSAKeyGenerator()
    ..init(
      ParametersWithRandom(
        RSAKeyGeneratorParameters(BigInt.from(65537), 2048, 32),
        random,
      ),
    );
  final key = generator.generateKeyPair().privateKey;
  final p = key.p!;
  final q = key.q!;
  final d = key.privateExponent!;
  final der = ASN1Sequence(
    elements: [
      for (final number in [
        BigInt.zero,
        key.modulus!,
        key.publicExponent!,
        d,
        p,
        q,
        d % (p - BigInt.one),
        d % (q - BigInt.one),
        q.modInverse(p),
      ])
        ASN1Integer(number),
    ],
  ).encode();

  final iv = Uint8List.fromList(List.generate(16, (i) => i * 7));
  final lock = MD5Digest().process(
    Uint8List.fromList([...utf8.encode(passphrase), ...iv.take(8)]),
  );
  final cipher = PaddedBlockCipher('AES/CBC/PKCS7')
    ..init(
      true,
      PaddedBlockCipherParameters(
        ParametersWithIV(KeyParameter(lock), iv),
        null,
      ),
    );
  final body = base64.encode(cipher.process(der));
  final salt = [for (final byte in iv) byte.toRadixString(16).padLeft(2, '0')];
  return _pem('RSA PRIVATE KEY', {
    'Proc-Type': '4,ENCRYPTED',
    'DEK-Info': 'AES-128-CBC,${salt.join().toUpperCase()}',
  }, body);
}

/// A PEM block of [type] with its [headers] and the base64 [body].
String _pem(String type, Map<String, String> headers, String body) => [
  '-----BEGIN $type-----',
  for (final header in headers.entries) '${header.key}: ${header.value}',
  '',
  for (var at = 0; at < body.length; at += 64)
    body.substring(at, min(at + 64, body.length)),
  '-----END $type-----',
  '',
].join('\n');
