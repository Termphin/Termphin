import 'dart:convert';
import 'dart:typed_data';

import '../ssh/remote_agent_service.dart' show powerShellCommandLine;
import 'command_specs.dart';
import 'command_usage.dart';
import 'live_source.dart';
import 'shell_command.dart';
import 'shell_words.dart';

/// Which shell answers "what could come next" on a host.
enum CompletionEngine { none, bash, fish, powershell }

/// What a host offers for completion, read once per connection.
class HostCompletionData {
  HostCompletionData({
    required List<String> history,
    required this.commands,
    required this.engine,
    this.bashCompletionPath,
    this.variables = const {},
  }) : history = [...history];

  /// Oldest first. Grows with what is typed in this app, since bash writes its
  /// history file only when the shell exits.
  final List<String> history;

  final Set<String> commands;

  final CompletionEngine engine;

  /// The bash-completion script to source, when the host has one.
  final String? bashCompletionPath;

  /// Names of the environment's variables. Their values never leave the host.
  final Set<String> variables;

  /// Commands run once under a name the host does not have: a typo, or an
  /// alias nothing here can see. Run again, it was no typo.
  final _unproven = <String>{};

  CommandUsage? _usage;

  /// What [remember] was given, oldest first, with the directory each
  /// command ran in when it was known. No history file records that.
  final List<({String command, String? directory})> _remembered = [];

  /// A fresh one each time: [remember] adds to it.
  static HostCompletionData get empty => HostCompletionData(
    history: const [],
    commands: const {},
    engine: CompletionEngine.none,
  );

  /// Which words were used where, over all of [history].
  CommandUsage usage(CommandSpecs specs) {
    final built = _usage;
    if (built != null && identical(built.specs, specs)) return built;
    return _usage = CommandUsage(specs)..addAll(history);
  }

  /// Whether [name] is a command here, as far as can be told from outside
  /// the shell.
  bool hasCommand(String name) =>
      commands.contains(name) ||
      shellBuiltins.contains(name) ||
      name.contains('/');

  void remember(String command, {String? directory}) {
    if (looksSecret(command) || command.contains('\n')) return;
    final name = ShellLine.parse(command).commands.first.name;
    if (commands.isNotEmpty &&
        engine != CompletionEngine.powershell &&
        !hasCommand(name) &&
        !history.contains(command) &&
        _unproven.add(command)) {
      return;
    }
    history.add(command);
    _usage?.add(command);
    if (history.length > _kMaxHistory) {
      history.removeRange(0, history.length - _kMaxHistory);
    }
    _remembered.add((command: command, directory: directory));
    if (_remembered.length > _kMaxHistory) {
      _remembered.removeRange(0, _remembered.length - _kMaxHistory);
    }
  }

  /// The commands remembered in [directory], oldest first.
  List<String> ranIn(String? directory) => directory == null
      ? const []
      : [
          for (final entry in _remembered)
            if (entry.directory == directory) entry.command,
        ];

  /// Takes over what [previous] remembered, for data read again from the
  /// host: the shell may not have written those commands to its history
  /// file yet, and the file never says where they ran.
  void carryOver(HostCompletionData previous) {
    for (final entry in previous._remembered) {
      remember(entry.command, directory: entry.directory);
    }
  }
}

/// Commands of the shell itself, which no directory on PATH lists.
const shellBuiltins = {
  'alias', 'bg', 'cd', 'echo', 'eval', 'exec', 'exit', 'export', 'fg', //
  'for', 'history', 'if', 'jobs', 'logout', 'popd', 'pushd', 'pwd', 'read',
  'set', 'source', 'test', 'type', 'ulimit', 'umask', 'unalias', 'unset',
  'wait', 'while',
};

const _kMaxHistory = 5000;

const _kMarker = '@@termphin:';

final _secretAssignment = RegExp(
  r'(pass(word|wd)?|token|secret|api[_-]?key|auth)\s*[=:]',
  caseSensitive: false,
);

final _inlinePassword = RegExp(r'\b(mysql|mariadb|mysqldump)\b.*\s-p\S');

/// A command that should neither be suggested nor kept: one the user hid from
/// history with a leading space, or one carrying a credential inline.
bool looksSecret(String command) =>
    command.startsWith(' ') ||
    command.contains('sshpass') ||
    _secretAssignment.hasMatch(command) ||
    _inlinePassword.hasMatch(command);

/// Runs [script] under `sh` whatever the login shell is: base64 needs no
/// quoting in sh, bash, zsh or fish alike.
String wrapForAnyShell(String script) =>
    'echo ${base64.encode(utf8.encode(script))} | base64 -d | sh';

String _b64(String value) => base64.encode(utf8.encode(value));

const _bashCompletionCandidates = [
  '/usr/share/bash-completion/bash_completion',
  '/etc/bash_completion',
  '/usr/local/share/bash-completion/bash_completion',
  '/opt/homebrew/share/bash-completion/bash_completion',
  '/usr/local/etc/bash_completion',
];

/// Where programs usually are besides what an exec finds on PATH: the user's
/// own shell adds these in files that only an interactive one reads.
const _morePath = r'''
for d in "$HOME/.local/bin" "$HOME/bin" "$HOME/.cargo/bin" "$HOME/go/bin" \
  "$HOME/.bun/bin" "$HOME/.npm-global/bin" "$HOME"/.nvm/versions/node/*/bin \
  /opt/homebrew/bin /usr/local/bin /usr/local/sbin /usr/sbin /sbin /snap/bin; do
  case ":$PATH:" in *":$d:"*) ;; *) [ -d "$d" ] && PATH=$PATH:$d ;; esac
done
export PATH
''';

/// Lists the host's shells, history files, commands on PATH and names of
/// variables, in sections [parseProbe] reads back.
String probeCommand() => wrapForAnyShell('''
exec 2>/dev/null
$_morePath
echo "${_kMarker}shell \${SHELL##*/}"
command -v bash >/dev/null && echo "${_kMarker}has bash"
command -v fish >/dev/null && echo "${_kMarker}has fish"
for f in ${_bashCompletionCandidates.join(' ')}; do
  if [ -r "\$f" ]; then echo "${_kMarker}bashcomp \$f"; break; fi
done
for f in "\$HOME/.bash_history" "\$HOME/.ash_history" "\$HOME/.zsh_history" "\$HOME/.local/share/fish/fish_history"; do
  [ -r "\$f" ] || continue
  echo "${_kMarker}history \${f##*/}"
  tail -n 3000 "\$f"
  echo
done
echo "${_kMarker}variables"
env | sed -n 's/^\\([A-Za-z_][A-Za-z0-9_]*\\)=.*/\\1/p'
echo "${_kMarker}commands"
IFS=:
for d in \$PATH; do [ -d "\$d" ] && ls -1 "\$d"; done | sort -u
''');

/// [probeCommand] for Windows: PSReadLine's history, and every cmdlet,
/// function, alias and program on PATH - a program by the name it is run
/// with, without its extension.
String powerShellProbeCommand() => powerShellCommandLine(r'''
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
'@@termphin:shell powershell'
$h = "$env:APPDATA\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt"
if (Test-Path -LiteralPath $h) {
  '@@termphin:history ConsoleHost_history.txt'
  Get-Content -LiteralPath $h -Tail 3000 -Encoding UTF8
}
'@@termphin:commands'
Get-Command -CommandType Alias, Function, Cmdlet | ForEach-Object Name
$ext = $env:PATHEXT -split ';' | Where-Object { $_ }
Get-Command -CommandType Application |
  Where-Object { $ext -contains $_.Extension } |
  ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_.Name) }
''');

/// Turns [probeCommand] or [powerShellProbeCommand]'s output into
/// [HostCompletionData].
///
/// Files carry no common clock, so the login shell's own history goes last
/// in the merged list: that is where what was run most recently is.
HostCompletionData parseProbe(Uint8List output) {
  String? shell;
  var hasBash = false;
  var hasFish = false;
  String? bashCompletionPath;
  final histories = <String, List<String>>{};
  final commands = <String>{};
  final variables = <String>{};

  String? section;
  String? historyFile;
  String? continued;
  for (final raw in _splitLines(output)) {
    var line = utf8.decode(
      historyFile == '.zsh_history' ? _unmetafy(raw) : raw,
      allowMalformed: true,
    );
    if (line.endsWith('\r')) line = line.substring(0, line.length - 1);
    if (section == 'history' && historyFile == '.zsh_history') {
      if (continued != null) line = '$continued\n$line';
      continued = null;
      if (line.endsWith(r'\') && !line.startsWith(_kMarker)) {
        continued = line.substring(0, line.length - 1);
        continue;
      }
    }
    if (_isPowerShellNoise(line)) continue;
    if (line.startsWith(_kMarker)) {
      final rest = line.substring(_kMarker.length);
      final space = rest.indexOf(' ');
      final key = space < 0 ? rest : rest.substring(0, space);
      final value = space < 0 ? '' : rest.substring(space + 1).trim();
      section = key;
      historyFile = null;
      switch (key) {
        case 'shell':
          shell = value;
        case 'has':
          if (value == 'bash') hasBash = true;
          if (value == 'fish') hasFish = true;
        case 'bashcomp':
          bashCompletionPath = value;
        case 'history':
          historyFile = value;
      }
      continue;
    }
    switch (section) {
      case 'history':
        final command = _historyEntry(line, historyFile);
        if (command != null && !looksSecret(command)) {
          (histories[historyFile ?? ''] ??= []).add(command);
        }
      case 'commands':
        final name = line.trim();
        if (name.isNotEmpty && !name.contains('/')) commands.add(name);
      case 'variables':
        if (line.trim().isNotEmpty) variables.add(line.trim());
    }
  }

  final engine = shell == 'powershell'
      ? CompletionEngine.powershell
      : shell == 'fish' && hasFish
      ? CompletionEngine.fish
      : hasBash
      ? CompletionEngine.bash
      : hasFish
      ? CompletionEngine.fish
      : CompletionEngine.none;
  final ownFile = switch (shell) {
    'zsh' => '.zsh_history',
    'fish' => 'fish_history',
    'powershell' => 'ConsoleHost_history.txt',
    _ => '.bash_history',
  };
  final history = [
    for (final entry in histories.entries)
      if (entry.key != ownFile) ...entry.value,
    ...?histories[ownFile],
  ];
  return HostCompletionData(
    history: history,
    commands: commands,
    engine: engine,
    bashCompletionPath: bashCompletionPath,
    variables: variables,
  );
}

/// One history file line as a command, or null for a line that is not one:
/// bash's `#1700000000` timestamps, zsh's `: 1700000000:0;` prefix, fish's
/// YAML-ish `- cmd:` records.
///
/// A command over several lines is dropped: typing it back sends each
/// newline as Enter, so its first line would run on its own. zsh writes one
/// with a backslash before each newline, which [parseProbe] joins up first.
String? _historyEntry(String line, String? file) {
  switch (file) {
    case '.zsh_history':
      final m = RegExp(r'^: \d+:\d+;(.*)$').firstMatch(line);
      line = m != null ? m.group(1)! : line;
    case 'fish_history':
      if (!line.startsWith('- cmd: ')) return null;
      line = line
          .substring('- cmd: '.length)
          .replaceAll(r'\n', '\n')
          .replaceAll(r'\\', r'\');
    default:
      if (RegExp(r'^#\d+$').hasMatch(line)) return null;
  }
  final command = line.trimRight();
  if (command.contains('\n')) return null;
  return command.trim().isEmpty ? null : command;
}

Iterable<Uint8List> _splitLines(Uint8List bytes) sync* {
  var start = 0;
  for (var i = 0; i < bytes.length; i++) {
    if (bytes[i] == 0x0a) {
      yield Uint8List.sublistView(bytes, start, i);
      start = i + 1;
    }
  }
  if (start < bytes.length) yield Uint8List.sublistView(bytes, start);
}

/// zsh writes bytes above 0x83 into its history escaped as 0x83 followed by
/// the byte xor 0x20.
Uint8List _unmetafy(Uint8List bytes) {
  if (!bytes.contains(0x83)) return bytes;
  final out = BytesBuilder(copy: false);
  for (var i = 0; i < bytes.length; i++) {
    if (bytes[i] == 0x83 && i + 1 < bytes.length) {
      out.addByte(bytes[++i] ^ 0x20);
    } else {
      out.addByte(bytes[i]);
    }
  }
  return out.toBytes();
}

/// Asks the host's own completion for every candidate for the last word of
/// [line], run in the directory the session's shell is in.
///
/// [cwdFile] is where the agent keeps that directory, relative to home; a
/// plain session has none and completes from home. When the directory is
/// known, the answer starts with it, for [completionDirectory].
///
/// bash gets the line in words cut as its own completion would cut them, and
/// the last of them without its quotes for the plain file fallback.
///
/// [live] is listed first, by `sh` alone, so it answers under
/// [CompletionEngine.none] too. A null [line] asks for nothing but that.
/// [directories] are gone through before either, as `cd src && ls` would.
String completeCommand(
  CompletionEngine engine,
  String? line, {
  LiveQuery? live,
  List<String> directories = const [],
  String? cwdFile,
  String? directory,
  String? bashCompletionPath,
}) {
  if (engine == CompletionEngine.powershell) {
    return _powerShellComplete(line ?? '', directory);
  }
  final script = StringBuffer('''
exec 2>/dev/null
$_morePath
t=
if command -v timeout >/dev/null; then t='timeout 3'; fi
''');
  if (cwdFile != null) {
    script.write('''
d=\$(cat "\$HOME/"${_shDecoded(cwdFile)})
[ -n "\$d" ] && cd -- "\$d" && printf '${_kMarker}cwd %s\\n' "\$PWD"
''');
  }
  for (final directory in directories) {
    script.write('''
d=${_shDecoded(directory)}
case \$d in "~") d=\$HOME ;; "~/"*) d=\$HOME/\${d#"~/"} ;; esac
cd -- "\$d" || exit
''');
  }
  if (live != null) {
    for (final source in live.sources) {
      script.write('''
echo '${_kMarker}live ${source.label}'
\$t sh -c ${_shDecoded('${live.environment}\n${source.script}')}
echo
''');
    }
  }
  final inner = switch (engine) {
    CompletionEngine.bash => ('bash', _bashScript(bashCompletionPath)),
    CompletionEngine.fish => ('fish', _fishScript),
    CompletionEngine.none || CompletionEngine.powershell => null,
  };
  if (line != null && inner != null) {
    script.write('''
echo '${_kMarker}server'
TERMPHIN_LINE=\$(printf %s '${_b64(line)}' | base64 -d)
TERMPHIN_WORDS='${_b64(completionWords(line).map((w) => '$w\n').join())}'
TERMPHIN_CUR=${_shDecoded(readLastWord(line, breaks: _kBashBreaks).plainTail)}
export TERMPHIN_LINE TERMPHIN_WORDS TERMPHIN_CUR
\$t ${inner.$1} -c ${_shDecoded(inner.$2)}
''');
  }
  return wrapForAnyShell('$script');
}

/// [text] for `sh` to put back together as one word, whatever is in it.
String _shDecoded(String text) =>
    '"\$(printf %s \'${_b64(text)}\' | base64 -d)"';

/// Where bash cuts a word for completion, of its `COMP_WORDBREAKS`: what
/// follows is completed alone, `--file=sr` as `sr`.
const _kBashBreaks = '=:';

/// Candidates for a `~/` path come back from bash-completion with the home
/// directory spelled out, and are given their `~` back to match what was
/// typed. Whether one is a directory is asked of the path expanded.
///
/// Arrays are filled line by line, not with `mapfile`: a Mac's own bash is
/// 3.2 and has none.
String _bashScript(String? completionPath) =>
    '''
exec 2>/dev/null
PS1='\$ '
${completionPath == null ? '' : '. ${_shQuote(completionPath)}'}
line=\$TERMPHIN_LINE
COMP_WORDS=()
while IFS= read -r w; do COMP_WORDS+=("\$w"); done < <(printf %s "\$TERMPHIN_WORDS" | base64 -d)
COMP_CWORD=\$(( \${#COMP_WORDS[@]} - 1 ))
COMP_LINE=\$line
COMP_POINT=\${#line}
COMP_TYPE=9
COMP_KEY=9
cur=\${COMP_WORDS[COMP_CWORD]}
prev=\${COMP_WORDS[COMP_CWORD-1]}
cmd=\${COMP_WORDS[0]}
COMPREPLY=()
spec=\$(complete -p -- "\$cmd")
if [[ -z \$spec ]] && declare -F _comp_load >/dev/null; then _comp_load -- "\$cmd"; spec=\$(complete -p -- "\$cmd"); fi
if [[ -z \$spec ]] && declare -F _completion_loader >/dev/null; then _completion_loader "\$cmd"; spec=\$(complete -p -- "\$cmd"); fi
if [[ \$spec =~ \\ -F\\ ([^ ]+) ]]; then
  "\${BASH_REMATCH[1]}" "\$cmd" "\$cur" "\$prev"
elif [[ -n \$spec ]]; then
  opts=\${spec#complete }
  opts=\${opts% *}
  while IFS= read -r w; do COMPREPLY+=("\$w"); done < <(eval "compgen \$opts -- \\"\\\$cur\\"")
fi
if (( ! \${#COMPREPLY[@]} )); then
  echo '${_kMarker}files'
  while IFS= read -r w; do COMPREPLY+=("\$w"); done < <(compgen -f -- "\$TERMPHIN_CUR")
fi
for c in "\${COMPREPLY[@]}"; do
  [[ \$TERMPHIN_CUR == "~/"* && \$c == "\$HOME/"* ]] && c="~/\${c#"\$HOME/"}"
  d=\$c
  [[ \$d == "~/"* ]] && d="\$HOME/\${d#"~/"}"
  [[ -d \$d && \$c != */ ]] && c="\$c/"
  printf '%s\\n' "\$c"
done | head -n 500
''';

const _fishScript = r'''
complete -C "$TERMPHIN_LINE" | head -n 500
''';

/// PowerShell's own completion, `TabExpansion2`. [directory] is where the
/// shell is, as its prompt last reported it; without one, home.
///
/// Its answers are reshaped to what was typed: a file here comes back as
/// `.\name`, and a path typed with `/` comes back with `\`.
String _powerShellComplete(String line, String? directory) =>
    powerShellCommandLine(
      _powerShellCompleteScript
          .replaceFirst('@@DIR@@', _psQuote(directory ?? ''))
          .replaceFirst('@@LINE@@', _psQuote(line)),
    );

const _powerShellCompleteScript = r'''
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
$line = @@LINE@@
$dir = @@DIR@@
if ($dir -and (Set-Location -LiteralPath $dir -PassThru)) {
  '@@termphin:cwd ' + (Get-Location).ProviderPath
}
$word = ($line -split '\s')[-1]
$slash = $word.Contains('/')
$r = TabExpansion2 -inputScript $line -cursorColumn $line.Length
foreach ($m in ($r.CompletionMatches | Select-Object -First 500)) {
  $c = $m.CompletionText
  if ($c.StartsWith('.\') -and -not ($word.StartsWith('.\') -or $word.StartsWith('./'))) {
    $c = $c.Substring(2)
  }
  if ($slash) { $c = $c.Replace('\', '/') }
  if ($m.ResultType -eq 'ProviderContainer' -and
      -not ($c.EndsWith('\') -or $c.EndsWith('/') -or $c.EndsWith("'"))) {
    if ($slash) { $c += '/' } else { $c += '\' }
  }
  $c
}
''';

/// A PowerShell literal. It takes the typographic single quotes for quotes
/// too, so those are doubled as well.
String _psQuote(String value) =>
    "'${value.replaceAllMapped(RegExp("['‘’‚‛]"), (m) => '${m[0]}${m[0]}')}'";

String _shQuote(String value) => "'${value.replaceAll("'", r"'\''")}'";

/// Windows PowerShell serialises progress onto stderr as CLIXML, which an
/// exec hands back mixed into stdout.
bool _isPowerShellNoise(String line) =>
    line.startsWith('#< CLIXML') || line.startsWith('<Objs ');

/// What a host said could come next.
class HostAnswer {
  const HostAnswer({
    this.live = const [],
    this.server = const [],
    this.onlyFiles = false,
  });

  /// From the [LiveSource]s asked, each standing for the whole word.
  final List<Candidate> live;

  /// From the host's own completion, each standing for the word after its
  /// last break ([LastWord.plainTail]).
  final List<Candidate> server;

  /// Whether [server] is merely the files here, the host knowing nothing of
  /// the command.
  final bool onlyFiles;
}

/// Reads [completeCommand]'s output. fish follows a candidate with a tab and
/// a description. [part] is as in [LiveSource.parse].
HostAnswer parseAnswer(Uint8List output, {String part = ''}) {
  final live = <Candidate>[];
  final server = <String, Candidate>{};
  var onlyFiles = false;
  LiveSource? source;
  var lines = <String>[];
  void endSource() {
    if (source != null) live.addAll(source.parse(lines, part: part));
    lines = [];
  }

  for (final line in const LineSplitter().convert(
    utf8.decode(output, allowMalformed: true),
  )) {
    if (line.startsWith(_kMarker)) {
      final [key, ...value] = line.substring(_kMarker.length).split(' ');
      switch (key) {
        case 'live':
          endSource();
          source = LiveSource.byLabel[value.join(' ')];
        case 'server':
          endSource();
          source = null;
        case 'files':
          onlyFiles = true;
      }
      continue;
    }
    if (source != null) {
      if (line.isNotEmpty) lines.add(line);
      continue;
    }
    final [name, ...about] = line.split('\t');
    final text = name.trimRight();
    if (text.isEmpty || _isPowerShellNoise(text)) continue;
    final note = about.join(' ').trim();
    server.putIfAbsent(
      text,
      () => Candidate(text, about: note.isEmpty ? null : note),
    );
  }
  endSource();
  return HostAnswer(
    live: live,
    server: server.values.toList(),
    onlyFiles: onlyFiles,
  );
}

/// The host's own completions out of [completeCommand]'s output.
List<String> parseCandidates(Uint8List output) => [
  for (final candidate in parseAnswer(output).server) candidate.text,
];

/// The directory [completeCommand] completed in, when it said.
String? completionDirectory(Uint8List output) {
  const prefix = '${_kMarker}cwd ';
  for (final line in const LineSplitter().convert(
    utf8.decode(output, allowMalformed: true),
  )) {
    if (line.startsWith(prefix)) {
      final directory = line.substring(prefix.length).trim();
      return directory.isEmpty ? null : directory;
    }
  }
  return null;
}
