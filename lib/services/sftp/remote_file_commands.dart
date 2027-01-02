import '../../utils/sftp_path.dart';
import '../ssh/remote_agent_service.dart'
    show powerShellCommandLine, shellQuote;

/// The commands the file browser has the server run, for what SFTP has no
/// request for or takes one round trip per file to do.
///
/// Each is a pure function from paths to one command line, in POSIX shell or,
/// where the path says Windows, PowerShell.

/// What PowerShell takes for a single quote, the curved ones among them.
final _psQuotes = RegExp("['\u2018\u2019\u201A\u201B]");

/// [value] as a PowerShell string nothing in it is read from.
String psLiteral(String value) =>
    "'${value.replaceAllMapped(_psQuotes, (quote) => '${quote[0]}' * 2)}'";

/// Errors go to stderr as one plain line; left uncaught, PowerShell over SSH
/// writes them as CLIXML.
String powerShellCommand(String body) => powerShellCommandLine(
  "\$ErrorActionPreference = 'Stop'; "
  'try { $body } catch { [Console]::Error.WriteLine(\$_.Exception.Message); '
  'exit 1 }',
);

/// Through `/bin/sh`, so a login shell like fish never gets to reinterpret the
/// quoting.
String posixCommand(String script) => '/bin/sh -c ${shellQuote(script)}';

/// [script] with a way to stop it: a line on stdin kills it. The signal
/// request SSH has for this is ignored by many servers, and closing the
/// channel leaves the program running. Losing the connection is not a line,
/// so what was started then runs to its end.
///
/// [script] has to become the program itself, by being a single command or
/// ending in `exec`, or the kill only reaches the shell around it.
String stoppable(String script) =>
    'exec 3<&0; ( $script ) </dev/null 3<&- & p=\$!; '
    '{ read -r _ <&3 && kill "\$p"; } >/dev/null 2>&1 & w=\$!; '
    'wait "\$p"; s=\$?; kill "\$w" 2>/dev/null; exit "\$s"';

String _path(String path) => shellQuote(path);

/// Deletes [path] and everything in it, never through a link.
String deleteTreeCommand(String path) =>
    posixCommand(stoppable('exec rm -rf -- ${_path(path)}'));

/// Finds what has [query] in its name below [directory], in any case, as
/// paths relative to it, [limit] at most. Folders that cannot be read are
/// passed over, and so are the kernel's own trees under `/`.
String findCommand(
  String directory,
  String query, {
  required bool showHidden,
  int limit = 300,
}) {
  final pattern = query.replaceAllMapped(
    RegExp(r'[\\*?\[\]]'),
    (match) => '\\${match[0]}',
  );
  final skipped = [
    if (directory == '/') ...['-path ./proc', '-path ./sys'],
    if (!showHidden) "-name '.?*'",
  ];
  final prune = skipped.isEmpty
      ? ''
      : '\\( ${skipped.join(' -o ')} \\) -prune -o ';
  final find = stoppable(
    'cd -- ${_path(directory)} && '
    'exec find . $prune-iname ${shellQuote('*$pattern*')} ! -name . -print '
    '2>/dev/null',
  );
  return posixCommand('( $find ) | head -n $limit');
}

/// The space everything below [path] takes, in kilobytes.
String folderSizeCommand(String path) =>
    posixCommand(stoppable('exec du -sk -- ${_path(path)} 2>/dev/null'));

/// How long all files below [path] are, in bytes. Links are not followed, or
/// what they lead to would be counted twice.
String windowsFolderSizeCommand(String path) => powerShellCommand(
  '\$sum = [long]0; '
  '\$left = [Collections.Generic.Stack[string]]::new(); '
  '\$left.Push(${psLiteral(sftpPathToDisplay(path))}); '
  'while (\$left.Count) { try { '
  'foreach (\$item in '
  '[IO.DirectoryInfo]::new(\$left.Pop()).EnumerateFileSystemInfos()) { '
  'if (\$item.Attributes -band 1024) { continue }; '
  'if (\$item -is [IO.FileInfo]) { \$sum += \$item.Length } '
  'else { \$left.Push(\$item.FullName) } } } catch {} }; '
  '\$sum',
);

/// The disk [path] is on.
String diskCommand(String path) =>
    posixCommand('LC_ALL=C; export LC_ALL; exec df -kP -- ${_path(path)}');

/// [diskCommand] on Windows: the size of the drive and what is free on it.
String windowsDiskCommand(String path) => powerShellCommand(
  '\$disk = [IO.DriveInfo]::new(${psLiteral(path.substring(1, 2))}); '
  '"\$(\$disk.TotalSize) \$(\$disk.AvailableFreeSpace)"',
);

/// Gives everything below [path] the permissions in [mode]. A file only
/// becomes executable if it already was for somebody: what opens a folder
/// would otherwise make a program of every text file in it.
String setModeTreeCommand(String path, int mode) {
  String of(int bits) => [
    if (bits & 4 != 0) 'r',
    if (bits & 2 != 0) 'w',
    if (bits & 1 != 0) 'X',
  ].join();
  final symbolic = 'u=${of(mode >> 6)},g=${of(mode >> 3)},o=${of(mode)}';
  return posixCommand('chmod -R $symbolic -- ${_path(path)}');
}

/// The kinds of archive the browser makes.
enum ArchiveFormat {
  tarGz('.tar.gz'),
  zip('.zip');

  const ArchiveFormat(this.extension);

  final String extension;
}

const _tarFlags = {
  '.tar.gz': 'z',
  '.tgz': 'z',
  '.tar.bz2': 'j',
  '.tbz2': 'j',
  '.tar.xz': 'J',
  '.txz': 'J',
  '.tar.zst': '',
  '.tar': '',
};

String? _archiveExtension(String name) {
  final lower = name.toLowerCase();
  for (final extension in ['.zip', ..._tarFlags.keys]) {
    if (lower.length > extension.length && lower.endsWith(extension)) {
      return extension;
    }
  }
  return null;
}

/// Whether the browser can unpack [name].
bool isArchive(String name) => _archiveExtension(name) != null;

/// [name] without what makes it an archive - the folder it unpacks into.
String archiveStem(String name) {
  final extension = _archiveExtension(name);
  return extension == null
      ? name
      : name.substring(0, name.length - extension.length);
}

/// An older Python takes file names for ASCII in the locale a command over SSH
/// gets, and fails on any other.
const _utf8 = 'export LC_ALL=C.UTF-8';

/// Runs [program], taking an exit code of 1 for success where [asked] prints
/// [maker]: GNU tar ends so when a file grew while it was read, and Info-ZIP
/// when it had something to remark, though all is there. From others it means
/// a failure.
///
/// The program cannot take the place of its shell then, so the shell passes
/// on being stopped.
String _forgiving(String program, String asked, String maker) =>
    '$program & c=\$!; trap "kill \$c" TERM; wait "\$c"; s=\$?; '
    '[ "\$s" = 1 ] && $asked 2>/dev/null | grep -q $maker && s=0; '
    'exit "\$s"';

/// Unpacks [archive] into [folder], an empty one made for it: an archive with
/// a hundred files at its top would otherwise spill them over what is there.
String extractCommand(String archive, String folder) {
  final extension = _archiveExtension(archive);
  if (isWindowsSftpPath(archive)) {
    final from = psLiteral(sftpPathToDisplay(archive));
    final to = psLiteral(sftpPathToDisplay(folder));
    return powerShellCommand(
      extension == '.zip'
          ? 'Expand-Archive -LiteralPath $from -DestinationPath $to'
          : 'tar.exe -xf $from -C $to; '
                'if (\$LASTEXITCODE) { exit \$LASTEXITCODE }',
    );
  }
  final from = _path(archive);
  final to = _path(folder);
  final unpack = extension == '.zip'
      ? 'if command -v unzip >/dev/null 2>&1; then '
            '${_forgiving('unzip -q $from -d $to', 'unzip -v', 'Info-ZIP')}; '
            'elif command -v python3 >/dev/null 2>&1; then '
            '$_utf8; exec python3 -m zipfile -e $from $to; '
            'elif command -v bsdtar >/dev/null 2>&1; then '
            'exec bsdtar -xf $from -C $to; '
            'else echo "unzip is not installed on this server" >&2; exit 127; '
            'fi'
      : 'exec tar -x${_tarFlags[extension] ?? ''}f $from';
  return posixCommand(stoppable('cd -- $to && { $unpack; }'));
}

/// GNU tar reads a backslash in a name it is given as an escape, and others
/// do not know the option against it.
const _asWritten =
    '\$(tar --version 2>/dev/null | grep -q GNU && echo --no-unquote) ';

/// Packs [names], all of them in [directory], into [archive].
String compressCommand(
  String directory,
  List<String> names,
  String archive, {
  required ArchiveFormat format,
}) {
  if (isWindowsSftpPath(directory)) {
    final to = psLiteral(sftpPathToDisplay(archive));
    final folder = psLiteral(sftpPathToDisplay(directory));
    final list = names.map(psLiteral).join(',');
    return powerShellCommand(
      'Set-Location -LiteralPath $folder; '
      '${format == ArchiveFormat.zip ? 'Compress-Archive -LiteralPath $list -DestinationPath $to' : 'tar.exe -czf $to -- ${names.map(psLiteral).join(' ')}; if (\$LASTEXITCODE) { exit \$LASTEXITCODE }'}',
    );
  }
  final to = _path(archive);
  final list = [
    for (final name in names) _path(name.startsWith('-') ? './$name' : name),
  ].join(' ');
  final pack = switch (format) {
    ArchiveFormat.tarGz => _forgiving(
      'tar -czf $to ${names.any((name) => name.contains(r'\')) ? _asWritten : ''}$list',
      'tar --version',
      'GNU',
    ),
    ArchiveFormat.zip =>
      'if command -v zip >/dev/null 2>&1; then exec zip -qr $to $list; '
          'elif command -v python3 >/dev/null 2>&1; then '
          '$_utf8; exec python3 -m zipfile -c $to $list; '
          'else echo "zip is not installed on this server" >&2; exit 127; fi',
  };
  return posixCommand(stoppable('cd -- ${_path(directory)} && { $pack; }'));
}

/// Printed by a command once it runs as root, so a refused password is told
/// from a command that failed.
const rootMarker = 'termphin-root-ok';

String _asRoot(String script, {required bool withPassword}) => posixCommand(
  'command -v sudo >/dev/null 2>&1 || '
  '{ echo "sudo is not installed on this server" >&2; exit 127; }; '
  'LC_ALL=C; export LC_ALL; '
  'exec sudo ${withPassword ? "-k -S -p ''" : '-n'} /bin/sh -c '
  '${shellQuote('echo $rootMarker; $script')}',
);

/// What [path] holds, read as root, after a line with [rootMarker].
///
/// With a password it is the first line on stdin. `-k` has sudo ask every
/// time, or a password it did not need would be left for the command.
String readAsRootCommand(String path, {required bool withPassword}) =>
    _asRoot('cat -- ${_path(path)}', withPassword: withPassword);

/// Puts what is in [source] into [path] as root, in place, so the file keeps
/// its owner, permissions and links. What was there is kept in a file only
/// root can read meanwhile, and put back when it cannot be finished. That
/// file is not made beside [path]: somebody who may write there could have
/// set a link in its place for root to follow.
///
/// [size] is how long the file was over SFTP. A server whose shell sees other
/// folders than its SFTP does would otherwise have a file of the same name
/// somewhere else overwritten.
String writeAsRootCommand(
  String source,
  String path, {
  required int? size,
  required bool withPassword,
}) {
  final from = _path(source);
  final to = _path(path);
  final same = size == null
      ? ''
      : '[ "\$(wc -c < $to | tr -d " ")" = $size ] || '
            '{ echo "the file changed on the server" >&2; exit 1; }; ';
  return _asRoot(
    '${same}b=\$(mktemp) && '
    '{ cat -- $to > "\$b" || { rm -f -- "\$b"; exit 1; }; } && '
    'if cat -- $from > $to; then rm -f -- "\$b"; '
    'else if cat -- "\$b" > $to; then rm -f -- "\$b"; '
    'else echo "what was there is in \$b" >&2; fi; exit 1; fi',
    withPassword: withPassword,
  );
}
