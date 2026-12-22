import 'dart:convert';

/// Something that can be typed next: the text, and one short line about it.
class Candidate {
  const Candidate(this.text, {this.about, this.runnable = true});

  final String text;

  final String? about;

  /// For a file: whether it can be run. A directory always counts.
  final bool runnable;

  @override
  bool operator ==(Object other) =>
      other is Candidate && other.text == text && other.about == about;

  @override
  int get hashCode => Object.hash(text, about);

  @override
  String toString() => about == null ? text : '$text ($about)';
}

/// Things only the host knows, each listed by a few lines of `sh` rather
/// than by the shell's own completion: that one takes seconds to list the
/// services of a machine with many, and a host may not have it at all.
///
/// Every script only reads. Units not loaded are read off their files:
/// `systemctl list-unit-files` takes most of a second. [label] is how `commands.yaml` names the source.
enum LiveSource {
  file('file', _files),
  dir('dir', _files),
  unit('unit', r'''
systemctl $TERMPHIN_USER list-units --all --plain --no-legend --no-pager --type=service,timer,socket | awk '{
  n = $1; up = $4 == "running"; $1 = $2 = $3 = $4 = ""; sub(/^ +/, "")
  if (up) print n "\t" $0; else rest = rest n "\t" $0 "\n"
} END { printf "%s", rest }'
if [ -n "$TERMPHIN_USER" ]; then
  ls "$HOME/.config/systemd/user" /etc/systemd/user /usr/lib/systemd/user
else
  ls /etc/systemd/system /usr/local/lib/systemd/system /usr/lib/systemd/system /lib/systemd/system
fi | grep -E '\.(service|timer|socket)$'
'''),
  container('container', r'''
$TERMPHIN_TOOL ps --format '{{.Names}}\t{{.Image}}, {{.Status}}'
'''),
  containerAny('container-any', r'''
$TERMPHIN_TOOL ps --format '{{.Names}}\t{{.Image}}, {{.Status}}'
$TERMPHIN_TOOL ps -a --format '{{.Names}}\t{{.Image}}, {{.Status}}'
'''),
  image('image', r'''
$TERMPHIN_TOOL images --format '{{.Repository}}:{{.Tag}}\t{{.Size}}' | grep -v '<none>'
'''),
  volume('volume', r'''
$TERMPHIN_TOOL volume ls --format '{{.Name}}'
'''),
  network('network', r'''
$TERMPHIN_TOOL network ls --format '{{.Name}}\t{{.Driver}}'
'''),
  service('service', r'''
eval "set -- $TERMPHIN_COMPOSE"
s=$($TERMPHIN_TOOL compose "$@" config --services)
[ -n "$s" ] || s=$($TERMPHIN_TOOL compose "$@" ps --services)
printf '%s\n' "$s"
'''),
  branch('branch', r'''
$g for-each-ref --sort=-committerdate --count=300 --format='%(HEAD)%(refname:short)%09%(committerdate:relative)' refs/heads
$g for-each-ref --sort=-committerdate --count=300 --format=' %(refname:lstrip=3)%09%(committerdate:relative)' refs/remotes | grep -v '^ HEAD'
'''),
  ownBranch('own-branch', r'''
$g for-each-ref --sort=-committerdate --count=300 --format='%(HEAD)%(refname:short)%09%(committerdate:relative)' refs/heads
'''),
  ref('ref', r'''
$g for-each-ref --sort=-committerdate --count=300 --format='%(HEAD)%(refname:short)%09%(committerdate:relative)' refs/heads
$g for-each-ref --sort=-committerdate --count=300 --format=' %(refname:lstrip=2)%09%(committerdate:relative)' refs/remotes | grep -v '/HEAD'
$g for-each-ref --sort=-creatordate --count=100 --format=' %(refname:short)%09%(creatordate:relative)' refs/tags
'''),
  remote('remote', r'$g remote'),
  changed('changed', r'$g ls-files -m -o --exclude-standard | head -n 500'),
  modified('modified', r'$g ls-files -m | head -n 500'),
  staged('staged', r'$g diff --cached --name-only --relative | head -n 500'),
  stash('stash', r"$g stash list --format='%gd%x09%s'"),
  npmScript('script', r'''
d=$PWD
while [ ! -f "$d/package.json" ] && [ -n "$d" ]; do d=${d%/*}; done
head -c 200000 "$d/package.json"
'''),
  target('target', r'''
for f in GNUmakefile makefile Makefile; do
  [ -f "$f" ] && { grep -E '^[A-Za-z0-9_][^:=#]*:([^=]|$)' "$f" | head -n 500; break; }
done
'''),
  hostName('host-name', _hosts),
  hostPath('host-path', _hosts),
  package('package', r'''
[ -n "$TERMPHIN_PREFIX" ] && apt-cache pkgnames "$TERMPHIN_PREFIX" | sort | head -n 3000
'''),
  installed('installed', r'''
case $TERMPHIN_NAME in
  dnf) rpm -qa --qf '%{NAME}\t%{SUMMARY}\n' ;;
  apk) apk info ;;
  pacman) pacman -Qq ;;
  *) dpkg-query -W -f '${Package}\t${binary:Summary}\n' ;;
esac | sort -u | head -n 5000
'''),
  pid('pid', r'''
{ ps -axo pid=,ppid=,comm= || ps -o pid,ppid,comm; } | awk -v me=$$ -v up=$PPID '$1 + 0 && $1 != 2 && $2 != 2 && $1 != me && $2 != me && $1 != up { p = $1; $1 = $2 = ""; sub(/^ +/, ""); print p "\t" $0 }' | sort -rn | head -n 500
'''),
  process('process', r'''
{ ps -axo pid=,ppid=,comm= || ps -o pid,ppid,comm; } | awk '$1 + 0 && $1 != 2 && $2 != 2 { $1 = $2 = ""; sub(/^ +/, ""); sub(/.*\//, ""); print }' | sort -u | head -n 500
'''),
  user('user', r'''
awk -F: '$3 == 0 || ($3 >= 1000 && $3 < 60000) { print $1 }' /etc/passwd
cut -d: -f1 /etc/passwd
'''),
  group('group', 'cut -d: -f1 /etc/group'),
  tmuxSession('tmux-session', r"tmux list-sessions -F '#{session_name}'");

  const LiveSource(this.label, this.script);

  final String label;

  final String script;

  static final byLabel = {for (final source in values) source.label: source};

  bool get isPath => this == file || this == dir;

  /// Candidates out of what [script] printed, each in the form the whole
  /// word would take. [part] is the directory part of the word being typed.
  List<Candidate> parse(List<String> lines, {String part = ''}) {
    final seen = <String>{};
    return [
      for (final candidate in switch (this) {
        file || dir => _parseFiles(lines, part),
        unit => _parseUnits(lines),
        branch || ref => _parseBranches(lines, currentFirst: false),
        ownBranch => _parseBranches(lines, currentFirst: true),
        npmScript => _parseScripts(lines),
        target => _parseTargets(lines),
        hostName => _parseHosts(lines),
        hostPath => [
          for (final host in _parseHosts(lines)) Candidate('${host.text}:'),
        ],
        _ => lines.map(_split),
      })
        if (candidate.text.isNotEmpty && seen.add(candidate.text)) candidate,
    ];
  }

  Iterable<Candidate> _parseFiles(List<String> lines, String part) sync* {
    for (final line in lines) {
      final directory = line.endsWith('/');
      if (this == dir && !directory) continue;
      final marked = line.endsWith('*');
      final name = marked || line.endsWith('=') || line.endsWith('|')
          ? line.substring(0, line.length - 1)
          : line;
      yield Candidate('$part$name', runnable: directory || marked);
    }
  }
}

/// Newest first: what was touched last is the file most likely meant. `-F`
/// tells directories and programs from the rest.
const _files = r'''
d=$TERMPHIN_PART
case $d in "~/"*) d=$HOME/${d#"~/"} ;; "") d=. ;; esac
ls -1ALFt -- "$d" | head -n 1000
''';

const _hosts = r'''
grep -i '^[[:space:]]*host[[:space:]]' "$HOME/.ssh/config"
cut -d' ' -f1 "$HOME/.ssh/known_hosts" | grep -v '^[|#@]'
''';

Candidate _split(String line) {
  final tab = line.indexOf('\t');
  if (tab < 0) return Candidate(line.trim());
  final about = line.substring(tab + 1).trim();
  return Candidate(
    line.substring(0, tab).trim(),
    about: about.isEmpty ? null : about,
  );
}

/// The system's own plumbing goes last, a template that needs a name after
/// its `@` nowhere. `.service` is what systemctl takes a bare name for.
Iterable<Candidate> _parseUnits(List<String> lines) {
  final plumbing = <Candidate>[];
  final units = <Candidate>[];
  for (final line in lines) {
    final unit = _split(line);
    if (unit.text.contains('@.')) continue;
    final name = unit.text.endsWith('.service')
        ? unit.text.substring(0, unit.text.length - '.service'.length)
        : unit.text;
    final system = RegExp(
      r'^(systemd-|user@|user-runtime-dir@|getty@|dbus|initrd-|dracut-|plymouth-)',
    ).hasMatch(name);
    (system ? plumbing : units).add(Candidate(name, about: unit.about));
  }
  return units.followedBy(plumbing);
}

/// Each line is `*` for the branch checked out or a blank, then the branch.
/// Nobody switches to or merges the one they are on, so it goes last there.
Iterable<Candidate> _parseBranches(
  List<String> lines, {
  required bool currentFirst,
}) {
  final branches = <Candidate>[];
  Candidate? current;
  for (final line in lines) {
    if (line.isEmpty) continue;
    final branch = _split(line.substring(1));
    if (line.startsWith('*')) {
      current = branch;
    } else {
      branches.add(branch);
    }
  }
  if (current == null) return branches;
  branches.removeWhere((b) => b.text == current!.text);
  return currentFirst ? [current, ...branches] : [...branches, current];
}

Iterable<Candidate> _parseScripts(List<String> lines) {
  try {
    final scripts = (jsonDecode(lines.join('\n')) as Map)['scripts'] as Map;
    return [
      for (final MapEntry(:key, :value) in scripts.entries)
        Candidate('$key', about: '$value'),
    ];
  } catch (_) {
    return const [];
  }
}

/// A rule's targets, with what follows `##` on its line, where makefiles by
/// custom say what the target does.
Iterable<Candidate> _parseTargets(List<String> lines) sync* {
  for (final line in lines) {
    final help = line.indexOf('##');
    final about = help < 0
        ? null
        : line.substring(help).replaceFirst(RegExp(r'^#+'), '').trim();
    for (final name
        in line.substring(0, line.indexOf(':')).trim().split(RegExp(r'\s+'))) {
      if (name.contains(RegExp(r'[$%]'))) continue;
      yield Candidate(name, about: about);
    }
  }
}

/// `Host a b` lines of the SSH config, then the names in known_hosts:
/// `name,address` or `[name]:port`. Patterns are no one's name.
Iterable<Candidate> _parseHosts(List<String> lines) sync* {
  final config = RegExp(r'^\s*host\s+', caseSensitive: false);
  for (final line in lines) {
    final match = config.firstMatch(line);
    final names = match != null
        ? line.substring(match.end).trim().split(RegExp(r'\s+'))
        : [
            line
                .split(',')
                .first
                .replaceFirst(RegExp(r'^\['), '')
                .replaceFirst(RegExp(r'\](:\d+)?$'), ''),
          ];
    for (final name in names) {
      if (!name.contains(RegExp('[*?!]'))) yield Candidate(name);
    }
  }
}

/// What to list on the host for the word being typed, and what the scripts
/// need to know to do it.
class LiveQuery {
  const LiveQuery({
    required this.sources,
    this.name = '',
    this.tool = '',
    this.part = '',
    this.prefix = '',
    this.userUnits = false,
    this.composeOptions = const [],
  });

  final List<LiveSource> sources;

  /// The command, as `commands.yaml` names it.
  final String name;

  /// The container program typed: `docker` or `podman`.
  final String tool;

  /// The word being typed up to its last slash.
  final String part;

  /// How a package's name begins: there are too many to list them all.
  final String prefix;

  /// Whether `--user` is on the line.
  final bool userUnits;

  /// The `-f` and `--profile` given to compose, with their values.
  final List<String> composeOptions;

  /// Two queries with the same key get the same answer.
  String get key => [
    for (final source in sources) source.isPath ? 'files' : source.label,
    name,
    tool,
    part,
    prefix,
    userUnits,
    ...composeOptions,
  ].join('\u0000');

  /// The variables the scripts read, as `sh` assignments. Whatever was typed
  /// goes through base64, so none of it is ever read as code; compose's
  /// options are quoted a second time, for the `eval` that splits them.
  String get environment {
    final quoted = composeOptions
        .map((o) => "'${o.replaceAll("'", r"'\''")}'")
        .join(' ');
    return '''
g='git --no-optional-locks -c core.quotePath=off'
TERMPHIN_NAME=${_decoded(name)}
TERMPHIN_TOOL=${tool == 'podman' ? 'podman' : 'docker'}
TERMPHIN_PART=${_decoded(part)}
TERMPHIN_PREFIX=${_decoded(prefix)}
TERMPHIN_USER=${userUnits ? '--user' : ''}
TERMPHIN_COMPOSE=${_decoded(quoted)}
''';
  }

  static String _decoded(String value) => value.isEmpty
      ? ''
      : "\$(printf %s '${base64.encode(utf8.encode(value))}' | base64 -d)";
}
