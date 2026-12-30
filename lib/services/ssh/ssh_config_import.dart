import 'dart:convert';
import 'dart:io';

import '../../utils/platform_info.dart';
import '../storage/ssh_key_storage.dart';
import 'ssh_certificate_details.dart';

/// One `Host` of an OpenSSH client config, with what ssh would use for it.
class SshConfigHost {
  const SshConfigHost({
    required this.alias,
    required this.hostName,
    required this.port,
    this.user,
    this.identityFile,
    this.certificateFile,
    this.jump,
  });

  /// The name after `Host` - what is typed after `ssh`.
  final String alias;
  final String hostName;
  final int port;
  final String? user;

  /// What to call the machine: a jump host written out as an address goes by
  /// its host alone.
  String get name => alias.contains(RegExp('[@:]')) ? hostName : alias;

  /// As written, `~` and all; null when the config names none.
  final String? identityFile;

  /// As written; null when the config names none.
  final String? certificateFile;

  /// The [alias] of the host it is reached through, itself in the list the
  /// config was read into; null when it is reached directly.
  final String? jump;
}

/// Why a host from the config cannot be brought in as it stands.
enum SshConfigProblem {
  /// No `IdentityFile` and none of ssh's default keys on disk - it signs in
  /// with a password, which the config never holds.
  noKey,

  /// The key is passphrase-protected; the passphrase is asked for in the
  /// machine form, not here.
  encryptedKey,

  /// The key file is missing, too large, or not text.
  unreadableKey,

  /// A machine with this address and user is already in the list.
  alreadyAdded,

  /// The host it is reached through cannot be brought in, so it would only
  /// be tried directly.
  jumpHost,
}

/// A host from the config together with the key it signs in with.
class SshConfigCandidate {
  const SshConfigCandidate({
    required this.host,
    required this.username,
    this.keyPath,
    this.keyPem,
    this.certificate,
    this.problem,
  });

  final SshConfigHost host;

  /// The config's `User`, or the local account as ssh itself falls back to.
  final String username;
  final String? keyPath;
  final String? keyPem;

  /// The certificate signed for that key: the one `CertificateFile` names, or
  /// the `<key>-cert.pub` ssh picks up by itself.
  final SshCertificateDetails? certificate;
  final SshConfigProblem? problem;

  bool get importable => problem == null;
}

/// The keys ssh tries when the config names none, in its order.
const kDefaultIdentityFiles = ['id_ed25519', 'id_ecdsa', 'id_rsa'];

const _maxKeyBytes = 1024 * 1024;

/// Reads an OpenSSH client config the way ssh does: for each host named
/// outright, every block whose pattern matches it is walked in file order and
/// the first value found for a keyword wins. Lines before the first `Host`
/// apply to every host.
///
/// Only what a machine here has a field for is read - `HostName`, `User`,
/// `Port`, `IdentityFile`, `CertificateFile`, `ProxyJump`. A `Host` that is only a pattern (`*`, `*.lan`) is
/// not a machine and lends its values to the others; `Match` blocks and
/// `Include` are stepped over. A jump host named only in a `ProxyJump` comes
/// after the hosts that have a block of their own.
List<SshConfigHost> parseSshConfig(String text) {
  final blocks = <_Block>[
    _Block(const ['*']),
  ];
  var skipping = false;
  for (final raw in const LineSplitter().convert(text)) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final match = RegExp(r'^(\S+?)(?:\s*=\s*|\s+)(.*)$').firstMatch(line);
    if (match == null) continue;
    final keyword = match.group(1)!.toLowerCase();
    final value = _unquote(match.group(2)!.trim());
    if (keyword == 'match') {
      skipping = true;
      continue;
    }
    if (keyword == 'host') {
      skipping = false;
      blocks.add(_Block(value.split(RegExp(r'\s+'))));
      continue;
    }
    if (skipping) continue;
    blocks.last.values.putIfAbsent(keyword, () => value);
  }

  final hosts = <String, SshConfigHost>{};
  final named = [
    for (final block in blocks.skip(1))
      for (final alias in block.patterns)
        if (!_isPattern(alias)) alias,
  ];

  void add(String alias, {_Hop? hop, String? through}) {
    if (hosts.containsKey(alias)) return;
    final name = hop?.host ?? alias;
    String? value(String keyword) {
      for (final block in blocks) {
        if (block.matches(name)) {
          final found = block.values[keyword];
          if (found != null) return found;
        }
      }
      return null;
    }

    final port = hop?.port ?? int.tryParse(value('port') ?? '');
    final proxyJump = value('proxyjump');
    final hops = proxyJump == null || proxyJump.toLowerCase() == 'none'
        ? const <_Hop>[]
        : [
            for (final written in proxyJump.split(','))
              ?_Hop.parse(written.trim()),
          ];
    hosts[alias] = SshConfigHost(
      alias: alias,
      hostName: (value('hostname') ?? name).replaceAll('%h', name),
      port: port != null && port > 0 && port < 65536 ? port : 22,
      user: hop?.user ?? value('user'),
      identityFile: value('identityfile'),
      certificateFile: value('certificatefile'),
      jump: through ?? hops.lastOrNull?.alias,
    );
    for (final (i, next) in hops.indexed) {
      if (named.contains(next.alias)) continue;
      add(next.alias, hop: next, through: i > 0 ? hops[i - 1].alias : null);
    }
  }

  named.forEach(add);
  return [
    for (final alias in named.toSet()) hosts[alias]!,
    for (final MapEntry(:key, :value) in hosts.entries)
      if (!named.contains(key)) value,
  ];
}

/// One `[user@]host[:port]` of a `ProxyJump`.
class _Hop {
  const _Hop(this.alias, this.host, this.user, this.port);

  static final _form = RegExp(
    r'^(?:ssh://)?(?:([^@]+)@)?(\[[^\]]+\]|[^:\[\]]+)(?::(\d+))?/?$',
  );

  static _Hop? parse(String written) {
    final match = _form.firstMatch(written);
    if (match == null) return null;
    final host = match.group(2)!.replaceAll(RegExp(r'[\[\]]'), '');
    return _Hop(
      written,
      host,
      match.group(1),
      int.tryParse(match.group(3) ?? ''),
    );
  }

  /// As written, which is a `Host` of the config when it is a bare name.
  final String alias;
  final String host;
  final String? user;
  final int? port;
}

class _Block {
  _Block(this.patterns);

  final List<String> patterns;
  final values = <String, String>{};

  /// As ssh: any positive pattern matching, and no negated one.
  bool matches(String alias) {
    var matched = false;
    for (final pattern in patterns) {
      if (pattern.startsWith('!')) {
        if (_glob(pattern.substring(1)).hasMatch(alias)) return false;
      } else if (_glob(pattern).hasMatch(alias)) {
        matched = true;
      }
    }
    return matched;
  }
}

bool _isPattern(String host) =>
    host.contains('*') || host.contains('?') || host.startsWith('!');

RegExp _glob(String pattern) => RegExp(
  '^${pattern.split('').map((c) => switch (c) {
    '*' => '.*',
    '?' => '.',
    _ => RegExp.escape(c),
  }).join()}\$',
);

String _unquote(String value) =>
    value.length >= 2 && value.startsWith('"') && value.endsWith('"')
    ? value.substring(1, value.length - 1)
    : value;

/// The user's home, where `~/.ssh` is; null where there is none to read.
///
/// A sandboxed Mac app is told its container as `HOME`; the folder the user
/// knows as home - and keeps `.ssh` in - is `/Users/<name>`. A strict Snap on
/// Linux puts its container in `HOME` and the real folder in
/// `SNAP_REAL_HOME`. [environment] replaces the process's own in tests.
String? sshHomeDirectory([Map<String, String>? environment]) {
  final env = environment ?? Platform.environment;
  if (isWindowsPlatform) {
    final profile = env['USERPROFILE'];
    return profile == null || profile.isEmpty ? null : profile;
  }
  final home = env['HOME'];
  final user = env['USER'];
  if (isMacOSPlatform &&
      home != null &&
      user != null &&
      home.contains('/Library/Containers/')) {
    return '/Users/$user';
  }
  if (isLinuxPlatform) {
    final realHome = env['SNAP_REAL_HOME'];
    if (realHome != null && realHome.isNotEmpty) return realHome;
  }
  return home == null || home.isEmpty ? null : home;
}

/// The hosts in `~/.ssh/config`, each with the key ssh would sign in with
/// read off disk. Empty when there is no config.
///
/// [existing] are the `user@host:port` of machines already in the list, so a
/// second run does not offer them again.
Future<List<SshConfigCandidate>> readSshConfigCandidates({
  required String home,
  Set<String> existing = const {},
  String? localUser,
}) async {
  final separator = Platform.pathSeparator;
  final sshDir = '$home$separator.ssh';
  final config = File('$sshDir${separator}config');
  if (!await config.exists()) return const [];
  final String text;
  try {
    text = await config.readAsString();
  } on Object {
    return const [];
  }
  final fallbackUser =
      localUser ??
      Platform.environment['USER'] ??
      Platform.environment['USERNAME'] ??
      '';

  final keys = <String, (String?, SshConfigProblem?)>{};
  Future<(String?, SshConfigProblem?)> readKey(String path) async =>
      keys[path] ??= await _readKey(path);

  final candidates = <SshConfigCandidate>[];
  for (final host in parseSshConfig(text)) {
    final username = host.user ?? fallbackUser;
    String? keyPath;
    if (host.identityFile case final named?) {
      keyPath = _expand(named, home: home, sshDir: sshDir);
    } else {
      for (final name in kDefaultIdentityFiles) {
        final path = '$sshDir$separator$name';
        if (await File(path).exists()) {
          keyPath = path;
          break;
        }
      }
    }
    String? pem;
    SshConfigProblem? problem;
    if (existing.contains(
      sshConfigIdentity(username, host.hostName, host.port),
    )) {
      problem = SshConfigProblem.alreadyAdded;
    } else if (keyPath == null) {
      problem = SshConfigProblem.noKey;
    } else {
      (pem, problem) = await readKey(keyPath);
    }
    final certificatePath = switch (host.certificateFile) {
      final named? => _expand(named, home: home, sshDir: sshDir),
      null => '$keyPath-cert.pub',
    };
    candidates.add(
      SshConfigCandidate(
        host: host,
        username: username,
        keyPath: keyPath,
        keyPem: pem,
        certificate: pem == null
            ? null
            : await _readCertificate(certificatePath),
        problem: problem,
      ),
    );
  }
  return _withoutUnreachable(candidates);
}

/// [candidates] with those that go through a host nobody can bring in marked
/// so ([SshConfigProblem.jumpHost]), however many hops away it is.
List<SshConfigCandidate> _withoutUnreachable(List<SshConfigCandidate> all) {
  final byAlias = {for (final c in all) c.host.alias: c};
  bool reachable(SshConfigCandidate candidate) {
    final passed = <String>{candidate.host.alias};
    var hop = candidate.host.jump;
    while (hop != null) {
      final through = byAlias[hop];
      if (through == null || !passed.add(hop)) return false;
      if (through.problem == SshConfigProblem.alreadyAdded) return true;
      if (!through.importable) return false;
      hop = through.host.jump;
    }
    return true;
  }

  return [
    for (final c in all)
      if (!c.importable || reachable(c))
        c
      else
        SshConfigCandidate(
          host: c.host,
          username: c.username,
          keyPath: c.keyPath,
          problem: SshConfigProblem.jumpHost,
        ),
  ];
}

/// The certificate in [path], when there is one there that can be read.
Future<SshCertificateDetails?> _readCertificate(String path) async {
  try {
    final file = File(path);
    if (!await file.exists() || await file.length() > _maxKeyBytes) return null;
    return SshCertificateDetails.tryParse(await file.readAsString());
  } on Object {
    return null;
  }
}

/// What makes two machines the same one for [readSshConfigCandidates].
String sshConfigIdentity(String username, String host, int port) =>
    '$username@${host.toLowerCase()}:$port';

Future<(String?, SshConfigProblem?)> _readKey(String path) async {
  try {
    final file = File(path);
    if (!await file.exists() || await file.length() > _maxKeyBytes) {
      return (null, SshConfigProblem.unreadableKey);
    }
    final pem = (await file.readAsString()).trim();
    if (pem.isEmpty) return (null, SshConfigProblem.unreadableKey);
    if (SshKeyStorage.isEncryptedPem(pem)) {
      return (null, SshConfigProblem.encryptedKey);
    }
    return (pem, null);
  } on Object {
    return (null, SshConfigProblem.unreadableKey);
  }
}

/// `~` and `%d` are the home directory; a bare name is looked for in `~/.ssh`.
String _expand(String path, {required String home, required String sshDir}) {
  final separator = Platform.pathSeparator;
  var expanded = path.replaceAll('%d', home);
  if (expanded == '~') return home;
  if (expanded.startsWith('~/') || expanded.startsWith('~\\')) {
    expanded = '$home$separator${expanded.substring(2)}';
  }
  final absolute =
      expanded.startsWith('/') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(expanded);
  return absolute ? expanded : '$sshDir$separator$expanded';
}
