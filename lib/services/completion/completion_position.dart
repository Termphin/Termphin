import 'dart:math' as math;

import 'command_specs.dart';
import 'command_usage.dart';
import 'live_source.dart';
import 'remote_completion.dart';
import 'shell_command.dart';
import 'shell_words.dart';

/// How words, names and paths read on a host: Windows ignores case, takes
/// either slash and is not unquoted here; bash completes a word after its
/// last `=` or `:` on its own.
class HostRules {
  const HostRules(this.engine);

  final CompletionEngine engine;

  bool get windows => engine == CompletionEngine.powershell;

  LastWord lastWord(String line) => readLastWord(
    line,
    posix: !windows,
    breaks: engine == CompletionEngine.bash ? '=:' : '',
  );

  bool starts(String text, String prefix) => windows
      ? text.toLowerCase().startsWith(prefix.toLowerCase())
      : text.startsWith(prefix);

  bool same(String a, String b) =>
      windows ? a.toLowerCase() == b.toLowerCase() : a == b;

  int lastSeparator(String word) => windows
      ? math.max(word.lastIndexOf('/'), word.lastIndexOf('\\'))
      : word.lastIndexOf('/');

  bool isDirectory(String path) =>
      path.endsWith('/') || (windows && path.endsWith('\\'));

  bool isRelative(String path) =>
      path.startsWith('./') || (windows && path.startsWith('.\\'));

  String escape(String text, {String? quote}) =>
      windows ? text : shellEscape(text, quote: quote);
}

/// The command the host's completion is asked about: everything up to the
/// word being typed, plus the part of that word up to its last slash or
/// break. Candidates for it are fetched once and narrowed locally as the
/// rest of the word is typed.
///
/// An option keeps its dash, or the host answers with files instead. The
/// first word is asked about as an argument to `ls`: command names are
/// already known locally, and what the host adds there is the files.
String completionQuery(
  String command, {
  CompletionEngine engine = CompletionEngine.bash,
}) {
  final rules = HostRules(engine);
  final word = rules.lastWord(command);
  final tail = word.rawTail;
  final dir =
      word.raw.substring(0, word.rawBreak) +
      tail.substring(0, rules.lastSeparator(tail) + 1);
  final option = tail.startsWith('--') ? '--' : '-';
  final query =
      word.before + (dir.isEmpty && tail.startsWith('-') ? option : dir);
  return word.before.trim().isEmpty ? 'ls ${query.trimLeft()}' : query;
}

/// Where on a command line the cursor is, and who can say what goes there:
/// the bundled specs at once ([known]), the host after a round trip ([live]
/// and [server]).
class CompletionPosition {
  CompletionPosition._({
    required this.rules,
    required this.shell,
    required this.text,
    required this.word,
    required this.usagePlace,
    this.known = const [],
    this.prefix = '',
    this.live,
    this.server,
    this.subcommand = false,
    this.names = false,
    this.repeats = false,
    this.extensions = const {},
    this.directories = const [],
    this.variable,
  });

  factory CompletionPosition.read(
    String line, {
    CommandSpecs? specs,
    CompletionEngine engine = CompletionEngine.bash,
  }) => _PositionReader(
    line,
    specs ?? CommandSpecs.none,
    HostRules(engine),
  ).read();

  final HostRules rules;

  final ShellLine shell;

  /// The command being typed, from its name to the cursor.
  final String text;

  final LastWord word;

  /// The key of this place in [CommandUsage].
  final String usagePlace;

  /// What the specs say goes here, each standing for the whole word.
  final List<Candidate> known;

  /// What the word already has before anything out of [live]: the `--unit=`
  /// of an option, the `root@` of a host.
  final String prefix;

  final LiveQuery? live;

  /// The command to ask the host's own completion about, or null when it has
  /// nothing to add.
  final String? server;

  /// Whether a subcommand goes here.
  final bool subcommand;

  /// Whether the name of a command goes here as an argument.
  final bool names;

  /// Whether a word used here before is worth offering again though neither
  /// the specs nor the host name it: an alias, a combination of options.
  final bool repeats;

  final Set<String> extensions;

  /// Where the command runs, from where the shell is.
  final List<String> directories;

  /// The variable being typed, when the word ends in one.
  final ({String name, bool braced})? variable;

  WordRole get role => shell.current.role;

  bool get isCommand => role == WordRole.command;

  bool get asksHost => live != null || server != null;

  /// Two positions with the same key get the same answer from the host.
  String get key =>
      [server ?? '', live?.key ?? '', ...directories].join('\u0001');
}

class _PositionReader {
  _PositionReader(this.line, this.specs, this.rules);

  final String line;

  final CommandSpecs specs;

  final HostRules rules;

  late final shell = ShellLine.parse(line, posix: !rules.windows);

  late final text = line.substring(shell.current.start);

  late final word = rules.lastWord(text);

  String get typed => word.plain;

  bool get hasServer => rules.engine != CompletionEngine.none;

  CompletionPosition read() {
    final command = shell.current;
    final variable = rules.windows || command.role == WordRole.free
        ? null
        : variableBeingTyped(command.words.last.raw);
    if (variable != null || command.role == WordRole.free) {
      return _at('', variable: variable);
    }
    final place = CommandUsage.placeOf(command, specs);
    return switch (command.role) {
      WordRole.command => _files(LiveSource.file, place),
      WordRole.redirect => _files(LiveSource.file, ''),
      _ => _argument(place),
    };
  }

  CompletionPosition _at(
    String usagePlace, {
    List<Candidate> known = const [],
    String prefix = '',
    LiveQuery? live,
    bool server = false,
    bool subcommand = false,
    bool names = false,
    bool repeats = false,
    Set<String> extensions = const {},
    List<String> directories = const [],
    ({String name, bool braced})? variable,
  }) {
    final ask = hasServer && (server || (rules.windows && live != null));
    return CompletionPosition._(
      rules: rules,
      shell: shell,
      text: text,
      word: word,
      usagePlace: usagePlace,
      known: known,
      prefix: prefix,
      live: rules.windows ? null : live,
      server: !ask
          ? null
          : rules.windows && shell.current.role != WordRole.command
          ? line.substring(0, shell.current.start) +
                completionQuery(text, engine: rules.engine)
          : completionQuery(text, engine: rules.engine),
      subcommand: subcommand,
      names: names,
      repeats: repeats,
      extensions: extensions,
      directories: [...shell.directories, ...directories],
      variable: variable,
    );
  }

  CompletionPosition _files(
    LiveSource source,
    String usagePlace, {
    List<String> directories = const [],
  }) => _at(
    usagePlace,
    directories: directories,
    live: LiveQuery(sources: [source], part: _directoryPart(typed)),
  );

  static String _directoryPart(String value) =>
      value.substring(0, value.lastIndexOf('/') + 1);

  static final _path = RegExp(r'^(/|\./|\.\./|~/)');

  CompletionPosition _argument(String usagePlace) {
    final words = [for (final word in shell.current.words) word.plain];
    final place = specs.place(words.sublist(0, words.length - 1));
    final argument = place.argument;
    if (place.option == null && typed.startsWith('-')) {
      return _option(usagePlace, place);
    }
    if (!rules.windows && _path.hasMatch(typed)) {
      final onlyDirectories =
          argument != null &&
          argument.sources.contains(LiveSource.dir) &&
          !argument.sources.contains(LiveSource.file);
      return _files(
        onlyDirectories ? LiveSource.dir : LiveSource.file,
        usagePlace,
        directories: place.directories,
      );
    }
    if (argument == null) {
      final known = [
        for (final MapEntry(:key, :value) in place.spec!.subcommands.entries)
          Candidate(key, about: value.about),
      ];
      return _at(
        usagePlace,
        known: known,
        subcommand: true,
        repeats: true,
        directories: place.directories,
        server: typed.isNotEmpty && !known.any((c) => c.text.startsWith(typed)),
      );
    }
    return _value(usagePlace, place, argument);
  }

  /// `-l`, `--fol`, or the value in `--unit=ngi`.
  CompletionPosition _option(String usagePlace, SpecPlace place) {
    final equals = typed.indexOf('=');
    if (equals > 0) {
      final value = place.spec?.option(typed.substring(0, equals))?.value;
      return _value(
        usagePlace,
        place,
        value ?? ArgumentSpec.askServer,
        prefix: typed.substring(0, equals + 1),
      );
    }
    final long = typed.startsWith('--');
    final known = [
      for (final option in place.spec?.options ?? const <OptionSpec>[])
        if (option.names.where((n) => !long || n.startsWith('--')).firstOrNull
            case final name?)
          Candidate(name, about: option.about),
    ];
    return _at(
      usagePlace,
      known: known,
      repeats: true,
      directories: place.directories,
      server:
          known.isEmpty || long || !known.any((c) => c.text.startsWith(typed)),
    );
  }

  CompletionPosition _value(
    String usagePlace,
    SpecPlace place,
    ArgumentSpec argument, {
    String prefix = '',
  }) {
    final value = typed.substring(prefix.length);
    final at = value.lastIndexOf('@') + 1;
    final hosts =
        argument.sources.contains(LiveSource.hostName) ||
        argument.sources.contains(LiveSource.hostPath);
    final name = shell.current.name;
    final fallback = argument.server && !hasServer && value.isNotEmpty;
    final sources = fallback ? const [LiveSource.file] : argument.sources;
    final needsPrefix =
        sources.length == 1 && sources.single == LiveSource.package;
    final prefixReady = value.length >= 2;
    return _at(
      usagePlace,
      known: [for (final v in argument.values) Candidate('$prefix$v')],
      prefix: hosts ? prefix + value.substring(0, at) : prefix,
      names: argument.names,
      repeats:
          sources.isEmpty && (argument.server || argument.values.isNotEmpty),
      extensions: argument.extensions,
      server: argument.server,
      directories: place.directories,
      live: sources.isEmpty || (needsPrefix && !prefixReady)
          ? null
          : LiveQuery(
              sources: sources,
              name: place.path.split(' ').first,
              tool: name.startsWith('podman') ? 'podman' : 'docker',
              part: sources.any((s) => s.isPath) ? _directoryPart(value) : '',
              prefix: needsPrefix ? value.substring(0, 2) : '',
              userUnits: shell.current.words.any((w) => w.plain == '--user'),
              composeOptions: place.composeOptions,
            ),
    );
  }
}
