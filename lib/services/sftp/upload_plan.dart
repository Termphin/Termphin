import 'dart:convert';
import 'dart:io';

import '../../models/remote_shell.dart';
import '../ssh/remote_agent_service.dart' show shellQuote, windowsQuote;
import '../terminal/terminal_text.dart' show isTypedInput;

/// Where a fast upload's files are going to land, and what gets pasted at the
/// cursor afterwards.
///
/// Split out of `SessionView` because it is arithmetic on strings, and the
/// parts of it that go wrong - two picked files colliding on one remote name,
/// a path with a space in it landing unquoted in a command - are invisible
/// until they have already overwritten something or split an argument in two.

/// A local file on its way to the server: what it is called there, and its
/// bytes - a file on disk, or a stream another app handed over.
class LocalUpload {
  LocalUpload({
    required this.name,
    required Stream<List<int>> Function() open,
    required Future<int?> Function() length,
  }) : _open = open,
       _length = length;

  LocalUpload.file(this.name, String path)
    : _open = (() => File(path).openRead()),
      _length = (() async {
        try {
          return await File(path).length();
        } on FileSystemException {
          return null;
        }
      });

  final String name;
  final Stream<List<int>> Function() _open;
  final Future<int?> Function() _length;

  /// From the first byte on every call, one stream at a time.
  Stream<List<int>> open() => _open();

  /// Null when the source does not say.
  Future<int?> length() => _length();

  /// The same file under another name.
  LocalUpload renamed(String name) => name == this.name
      ? this
      : LocalUpload(name: name, open: _open, length: _length);
}

/// A name safe to paste unquoted into a shell: spaces or other punctuation in
/// the original filename would otherwise split into extra arguments the moment
/// it lands in the terminal. Letters of every script stay, which no shell
/// takes for anything but text.
///
/// A long one loses its beginning, never its extension: a Linux file name
/// takes 255 bytes, and a timestamp may still go in front.
String sanitizedUploadName(String name) {
  final cleaned = name.replaceAll(_unsafeInNames, '_').runes.toList();
  var bytes = 0;
  var start = cleaned.length;
  while (start > 0 && cleaned.length - start < 120) {
    bytes += utf8.encode(String.fromCharCode(cleaned[start - 1])).length;
    if (bytes > 200) break;
    start--;
  }
  return String.fromCharCodes(cleaned, start);
}

final _unsafeInNames = RegExp(r'[^\p{L}\p{M}\p{N}._-]+', unicode: true);

/// The scratch directory out of what the shell printed when asked for it, or
/// `/tmp` when that is not a path.
///
/// Only the last line counts: a login script that writes something of its own
/// (a banner, or the error from a broken `.bashrc` line) prints it before the
/// answer. Anything left that is not absolute would otherwise become the
/// upload's directory, and every upload into it fails as "not found". Over
/// PowerShell the answer is a Windows path (`C:\Users\me\AppData\Local\Temp\`),
/// which SFTP spells `/C:/Users/me/AppData/Local/Temp`.
String tmpDirectoryFromOutput(String output, {required bool powershell}) {
  final lines = [
    for (final line in output.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  if (lines.isEmpty) return '/tmp';
  final answer = lines.last;
  if (!powershell) return answer.startsWith('/') ? answer : '/tmp';
  if (!RegExp(r'^[A-Za-z]:[\\/]').hasMatch(answer)) return '/tmp';
  return '/${answer.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '')}';
}

/// Remote paths for one batch of picked files, in the order they were picked.
///
/// [timestamped] is for the scratch directory, where a plain name would
/// collide with the next upload; a directory the user is actually sitting in
/// gets to keep its names.
///
/// Names are made unique *within the batch* either way. A timestamp is not
/// enough on its own: several files picked together are uploaded inside the
/// same millisecond, so two same-named files from different folders would
/// otherwise resolve to one path and the second would quietly overwrite the
/// first. Uniquing is by insertion, so the first file of a name keeps it.
List<String> planUploadPaths({
  required Iterable<String> fileNames,
  required String directory,
  required bool timestamped,
  DateTime? now,
}) {
  final stamp = timestamped
      ? '${(now ?? DateTime.now()).millisecondsSinceEpoch}_'
      : '';
  final base = directory.endsWith('/')
      ? directory.substring(0, directory.length - 1)
      : directory;

  final taken = <String>{};
  return [
    for (final name in fileNames)
      '$base/${_unique('$stamp${sanitizedUploadName(name)}', taken)}',
  ];
}

String _unique(String name, Set<String> taken) {
  if (taken.add(name)) return name;
  final dot = name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final extension = dot > 0 ? name.substring(dot) : '';
  for (var n = 2; ; n++) {
    final candidate = '$stem-$n$extension';
    if (taken.add(candidate)) return candidate;
  }
}

/// What a finished fast upload offers to paste at the cursor.
///
/// Quoted per shell rather than pasted raw: [sanitizedUploadName] only cleans
/// the file's own name, and the directory it landed in is the user's - a
/// Windows temp path under `C:/Users/Jan Kowalski` splits into two arguments
/// the moment it is pasted bare. Several paths are separated by spaces so the
/// whole batch reads as one command's arguments.
String uploadPasteText(Iterable<String> displayPaths, RemoteShellType shell) {
  final quote = shell == RemoteShellType.powershell ? windowsQuote : shellQuote;
  return displayPaths.map(quote).join(' ');
}

/// Counts what the user types into a terminal, so an upload can tell
/// whether anything was typed while it ran.
///
/// Only keys count. The terminal also answers on its own - a focus report
/// when the window comes back from a file picker, a cursor position some
/// prompts ask for every time they draw - and counting those made every
/// upload look interrupted, so its paths were offered instead of typed in.
class TypingCounter {
  int _serial = 0;

  /// Changes each time something typed is heard.
  int get serial => _serial;

  void hear(List<int> bytes) {
    if (isTypedInput(bytes)) _serial++;
  }
}

/// What a finished terminal upload does with its paths.
enum UploadPasteAction {
  /// Types them in.
  paste,

  /// Offers them in a menu at the cursor.
  offer,

  /// Keeps them for the next time the terminal is on screen.
  hold,
}

/// Typing the paths in unasked is only safe when nothing moved under the
/// user: the terminal is the one on screen, the upload started the moment it
/// was asked for, and nothing was typed meanwhile. An upload that waited in
/// the queue can end long after, mid-way through another command.
UploadPasteAction uploadPasteAction({
  required bool terminalShown,
  required bool autoPaste,
  required bool waited,
  required bool typedMeanwhile,
}) {
  if (!terminalShown) return UploadPasteAction.hold;
  if (autoPaste && !waited && !typedMeanwhile) return UploadPasteAction.paste;
  return UploadPasteAction.offer;
}
