import 'dart:convert';

import 'package:dartssh2/dartssh2.dart';

import 'remote_agent_service.dart' show shellQuote;

/// Whether the account already let the key in before it was copied.
enum KeyCopyOutcome { added, alreadyThere }

/// What signing in with a key just copied showed.
enum KeyCheck {
  /// The server let the key in.
  works,

  /// The server knows the key and still did not let it in on its own: it
  /// takes no keys, or wants a second step.
  refused,

  /// Not tried, or the try said nothing about the key: it is locked with a
  /// passphrase nobody gave, or the connection failed for another reason.
  unknown,
}

typedef KeyCopyResult = ({KeyCopyOutcome outcome, KeyCheck check});

enum KeyCopyFailure {
  /// A Windows machine keeps administrators' keys in a file of its own, with
  /// permissions of its own, which [addAuthorizedKey] does not write.
  windows,

  /// The key has no public half that could go on a line of the file.
  invalidKey,

  /// The machine did not do it; [KeyCopyException.detail] is its own words.
  failed,
}

class KeyCopyException implements Exception {
  const KeyCopyException(this.failure, [this.detail = '']);

  final KeyCopyFailure failure;
  final String detail;

  @override
  String toString() => detail.isEmpty ? failure.name : detail;
}

final _keyType = RegExp(r'^[A-Za-z0-9@.\-]+$');
final _keyBlob = RegExp(r'^[A-Za-z0-9+/]+={0,2}$');
final _unsafeInComment = RegExp(r'''[\x00-\x1f\x7f'"\\`$!]''');

/// The one line [publicKey] takes in `authorized_keys`.
///
/// The comment is the key's name, which the user types, so whatever a line of
/// that file or some login shell would read as more than text is dropped from
/// it. Throws [KeyCopyException] when it is not a public key at all.
String authorizedKeyLine(String publicKey) {
  final parts = publicKey.trim().split(RegExp(r'\s+'));
  if (parts.length < 2 ||
      !_keyType.hasMatch(parts[0]) ||
      !_keyBlob.hasMatch(parts[1])) {
    throw const KeyCopyException(KeyCopyFailure.invalidKey);
  }
  final comment = parts
      .skip(2)
      .join(' ')
      .replaceAll(_unsafeInComment, '')
      .trim();
  return [parts[0], parts[1], if (comment.isNotEmpty) comment].join(' ');
}

const _marker = 'termphin-key=';

/// The command that adds [line] to the signed-in account's
/// `authorized_keys`, as `ssh-copy-id` does.
///
/// It only ever adds: a key already listed, with options or without, is left
/// as it is, a last line without a newline gets one first so the two keys do
/// not run together, and nothing else about signing in is touched. The
/// folder and the file lose write access for others, without which `sshd`
/// ignores them. Root on OpenWrt keeps its keys where Dropbear looks.
///
/// One line with no newline in it, because csh does not take one in quotes.
String addAuthorizedKeyCommand(String line) {
  final entry = line.split(' ').take(2).join(' ');
  final script = [
    'umask 077',
    'k=${shellQuote(line)}',
    'e=${shellQuote(entry)}',
    'cd || exit 1',
    'd=.ssh',
    'if [ -f /etc/openwrt_release ] && [ "\$(id -u)" = 0 ]; '
        'then d=/etc/dropbear; fi',
    'f="\$d/authorized_keys"',
    'mkdir -p "\$d" || exit 1',
    'if [ -f "\$f" ] && grep -v "^[[:space:]]*#" "\$f" | grep -qF "\$e"; '
        'then echo ${_marker}present; exit 0; fi',
    'if [ -s "\$f" ] && [ -n "\$(tail -c 1 "\$f")" ]; '
        'then echo >> "\$f" || exit 1; fi',
    'echo "\$k" >> "\$f" || exit 1',
    'chmod go-w "\$d" "\$f" || exit 1',
    'if command -v restorecon >/dev/null 2>&1; '
        'then restorecon -F "\$d" "\$f" >/dev/null 2>&1; fi',
    'echo ${_marker}added',
  ].join('; ');
  return '/bin/sh -c ${shellQuote(script)}';
}

/// Lets [publicKey] into the account [client] is signed in to.
///
/// Throws [KeyCopyException] when it could not.
Future<KeyCopyOutcome> addAuthorizedKey(
  SSHClient client,
  String publicKey,
) async {
  final line = authorizedKeyLine(publicKey);
  if (client.remoteVersion?.contains('Windows') ?? false) {
    throw const KeyCopyException(KeyCopyFailure.windows);
  }
  final result = await client.runWithResult(addAuthorizedKeyCommand(line));
  final output = utf8.decode(result.stdout, allowMalformed: true);
  if (output.contains('${_marker}added')) return KeyCopyOutcome.added;
  if (output.contains('${_marker}present')) return KeyCopyOutcome.alreadyThere;
  throw KeyCopyException(
    KeyCopyFailure.failed,
    utf8.decode(result.stderr, allowMalformed: true).trim(),
  );
}
