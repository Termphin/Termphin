import 'dart:async';

import 'package:flutter/foundation.dart';

import '../settings/setting.dart';
import 'command_specs.dart';
import 'command_usage.dart';
import 'completion_position.dart';
import 'live_source.dart';
import 'remote_completion.dart';
import 'shell_command.dart';
import 'shell_words.dart';

final Setting<bool> commandSuggestionsSetting = Setting.boolean(
  'command_suggestions_enabled',
  fallback: true,
);

/// The `whats_new.yaml` highlight that explains autocomplete, opened from
/// beside its setting.
const kAutocompleteExplainerId = 'command-suggestions';

enum SuggestionKind { history, word }

class CommandSuggestion {
  const CommandSuggestion({
    required this.label,
    required this.insert,
    required this.kind,
    this.erase = 0,
    this.about,
  });

  final String label;

  /// One short line about it, where there is one.
  final String? about;

  /// Characters deleted before [insert] is typed, when the suggestion
  /// rewrites what is on the line rather than adding to it: `te` becoming
  /// `./test`.
  final int erase;

  /// What is typed when the suggestion is taken: the rest of it, never the
  /// part already on the line.
  final String insert;

  final SuggestionKind kind;

  @override
  bool operator ==(Object other) =>
      other is CommandSuggestion &&
      other.label == label &&
      other.insert == insert &&
      other.kind == kind &&
      other.about == about &&
      other.erase == erase;

  @override
  int get hashCode => Object.hash(label, insert, kind, erase, about);

  @override
  String toString() => '$kind($label -> "$insert")';
}

const _kLineMatches = 3;

/// Most rewrites offered for a word nothing starts with.
const _kTypoMatches = 3;

/// Shortest text looked for in the middle of past commands.
const _kSearchLength = 3;

/// What output is most often piped into, for before there is history to say.
const _kFilters = ['grep', 'less', 'head', 'tail', 'sort', 'wc'];

/// Whether typing [text] would press keys rather than write it. A file name
/// may hold any byte but a slash, and the shell acts on some as it reads
/// them, quoted or not: a Ctrl+O runs the line. Nothing that has one is
/// offered.
bool _hasControl(String text) => text.contains(_control);

final _control = RegExp(r'[\x00-\x1f\x7f-\x9f]');

/// How a word is matched against a candidate. Each looser one is tried only
/// when the one before it found nothing, and rewrites the word rather than
/// finishing it.
enum _Match { exact, caseless, typo }

/// Unique commands, most recent first - what zsh-autosuggestions and fish
/// do. The first is the guess a user can predict; a frequency score kept old
/// habits on top.
///
/// What was run [here], in the directory the shell is in, goes before the
/// rest, as fish and atuin rank it: the same command line tends to be run
/// in the same place again.
List<String> rankHistory(List<String> history, {List<String> here = const []}) {
  final seen = <String>{};
  return [
    for (final command in here.reversed)
      if (seen.add(command)) command,
    for (final command in history.reversed)
      if (seen.add(command)) command,
  ];
}

/// One thing that could go at the cursor, before it is matched.
class _Choice {
  const _Choice(this.text, {this.about, this.run = false, this.used = false});

  /// The word, or the part of it after its last break.
  final String text;

  final String? about;

  /// A file to run from here: `./name`, in place of the word.
  final bool run;

  /// Whether it was used in this place before, or is well known: better than
  /// a program that merely exists.
  final bool used;
}

/// Suggestions for [line], from past commands ([ranked], [usage]), the specs
/// and what the host said ([answer], null until it did).
///
/// Nothing on an empty line: a list of whatever is in the folder, unasked, is
/// noise. The likeliest whole command from history goes first, then words,
/// then the other whole commands, so neither kind crowds out the other.
/// Words are ranked by how often and how lately they were used in the same
/// place, and [here], in the same directory, above all. With [afterUnknown]
/// the word before is no command, file or option anyone knows, and what
/// follows it would be a guess: only history is left.
///
/// Words are matched as the program gets them, unquoted, and what is typed
/// is quoted again the way the word already is. When nothing starts with the
/// word, it is matched regardless of case, then one typo away - a phone
/// keyboard capitalises and mistypes - and rewritten when taken. When that
/// finds nothing either, past commands with the text anywhere in them are
/// offered in place of the line.
///
/// A directory is gone into and `--opt=` takes its value, so neither is
/// followed by a space.
List<CommandSuggestion> suggest(
  String line,
  HostCompletionData data, {
  List<String> ranked = const [],
  HostAnswer? answer,
  CommandSpecs? specs,
  CommandUsage? usage,
  CommandUsage? here,
  CompletionPosition? position,
  bool afterUnknown = false,
  int limit = 12,
}) {
  if (line.trim().isEmpty) return const [];
  specs ??= CommandSpecs.none;
  usage ??= CommandUsage(specs)..addAll(ranked.reversed);
  position ??= CompletionPosition.read(line, specs: specs, engine: data.engine);
  final rules = position.rules;
  final history = _historyLines(line, position, ranked);
  final words = afterUnknown
      ? const <CommandSuggestion>[]
      : position.variable != null
      ? _variables(position, data)
      : _words(
          position,
          _choices(position, data, answer, specs, usage, here),
          rules,
          limit,
        );
  final seen = <(String, int)>{};
  final result = [
    for (final suggestion in [
      ...history.take(1),
      ...words.take(limit - history.length),
      ...history.skip(1),
    ])
      if (suggestion.insert.isNotEmpty &&
          seen.add((suggestion.insert, suggestion.erase)))
        suggestion,
  ];
  if (result.isNotEmpty) return result;
  return _search(line, ranked);
}

/// Past commands that begin with the line, then those that begin with the
/// command being typed on it: after `cd app && git pu`, `git push`.
List<CommandSuggestion> _historyLines(
  String line,
  CompletionPosition position,
  List<String> ranked,
) {
  final result = <CommandSuggestion>[];
  final command = position.text;
  for (final typed in {line, if (command.trim().length > 1) command}) {
    for (final past in ranked) {
      if (result.length >= _kLineMatches) return result;
      if (past.length > typed.length &&
          !_hasControl(past) &&
          position.rules.starts(past, typed) &&
          past.substring(typed.length).trim().isNotEmpty) {
        result.add(
          CommandSuggestion(
            label: past,
            insert: past.substring(typed.length),
            kind: SuggestionKind.history,
          ),
        );
      }
    }
  }
  return result;
}

/// Past commands with every word of [line] somewhere in them, to take its
/// place: `nginx` finds `sudo systemctl restart nginx`.
List<CommandSuggestion> _search(String line, List<String> ranked) {
  final terms = line.toLowerCase().trim().split(RegExp(r'\s+'));
  if (line.trim().length < _kSearchLength) return const [];
  return [
    for (final past
        in ranked
            .where((past) {
              final text = past.toLowerCase();
              return !_hasControl(past) &&
                  past.trim() != line.trim() &&
                  terms.every(text.contains);
            })
            .take(_kLineMatches))
      CommandSuggestion(
        label: past,
        insert: past,
        kind: SuggestionKind.history,
        erase: line.runes.length,
      ),
  ];
}

List<CommandSuggestion> _variables(
  CompletionPosition position,
  HostCompletionData data,
) {
  final (:name, :braced) = position.variable!;
  final names = {
    ...position.shell.assigned,
    ...data.variables.toList()..sort((a, b) => a.length.compareTo(b.length)),
  };
  return [
    for (final candidate in names)
      if (candidate != name &&
          candidate.startsWith(name) &&
          !_hasControl(candidate))
        CommandSuggestion(
          label: '\$$candidate',
          insert: '${candidate.substring(name.length)}${braced ? '}' : ''}',
          kind: SuggestionKind.word,
        ),
  ];
}

/// Everything that could go at the cursor, best first. A word the command
/// already has is not offered to it again.
List<_Choice> _choices(
  CompletionPosition position,
  HostCompletionData data,
  HostAnswer? answer,
  CommandSpecs specs,
  CommandUsage usage,
  CommandUsage? here,
) {
  final rules = position.rules;
  final place = position.usagePlace;
  double score(String word) =>
      usage.score(place, word) + 3 * (here?.score(place, word) ?? 0);

  /// Highest score first; what has none keeps its order.
  List<T> byScore<T>(Iterable<T> items, String Function(T) text) {
    final scored = [
      for (final (i, item) in items.indexed) (item, score(text(item)), i),
    ];
    scored.sort((a, b) {
      final order = b.$2.compareTo(a.$2);
      return order != 0 ? order : a.$3.compareTo(b.$3);
    });
    return [for (final (item, _, _) in scored) item];
  }

  if (position.isCommand) {
    final proven = data.commands.isEmpty ? 1 : 2;
    final again = usage.words(place, times: proven).toSet();
    final used = byScore(
      usage.words(place).where((n) => again.contains(n) || data.hasCommand(n)),
      (name) => name,
    );
    final typed = position.word.plain;
    if (typed.isEmpty) {
      return [
        for (final name in {
          ...used,
          if (position.shell.current.after == '|')
            ..._kFilters.where(data.commands.contains),
        })
          _Choice(name, about: specs.about(name), used: true),
      ];
    }
    final path = rules.lastSeparator(typed) >= 0;
    final files = answer == null
        ? const <Candidate>[]
        : [...answer.live, ...answer.server].where((c) => c.runnable);
    if (path) {
      return [for (final file in _visible(files, typed)) _Choice(file.text)];
    }
    final names =
        {...data.commands, ...shellBuiltins.where(specs.knows)}.toList()
          ..sort((a, b) {
            final byLength = a.length.compareTo(b.length);
            return byLength != 0 ? byLength : a.compareTo(b);
          });
    final elsewhere = byScore(
      usage.words(CommandUsage.plainCommand).where((n) => data.hasCommand(n)),
      (name) => name,
    );
    return [
      for (final name in {...used, ...elsewhere, ...names.where(specs.knows)})
        _Choice(name, about: specs.about(name), used: true),
      for (final file in _visible(files, typed))
        if (!rules.isRelative(file.text)) _Choice(file.text, run: true),
      for (final name in names) _Choice(name, about: specs.about(name)),
    ];
  }

  final typed = position.word.plain;
  final cut = position.word.plainBreak;
  final start = typed.substring(0, cut);

  /// A whole word as the part of it after the break, or null for one that
  /// goes another way before it.
  Candidate? tail(Candidate whole) => whole.text.startsWith(start)
      ? Candidate(whole.text.substring(cut), about: whole.about)
      : null;

  final live = [
    for (final candidate in answer?.live ?? const <Candidate>[])
      Candidate('${position.prefix}${candidate.text}', about: candidate.about),
  ];
  final files = position.live?.sources.any((s) => s.isPath) ?? false;
  final whole = [
    ...position.known,
    ..._preferred(files ? _visible(live, typed) : live, position.extensions),
    if (position.names && typed.isNotEmpty)
      for (final name in data.commands)
        Candidate(name, about: specs.about(name)),
    if (position.repeats)
      for (final word in usage.words(
        place,
        times: typed.startsWith('-') ? 1 : 2,
      ))
        if (!word.contains('/')) Candidate(word),
  ];
  final server = answer == null || (answer.onlyFiles && typed.isEmpty)
      ? const <Candidate>[]
      : answer.server;
  final earlier = position.shell.current.words;
  final seen = {
    for (final word in earlier.take(earlier.length - 1))
      if (word.plain.startsWith(start)) word.plain.substring(cut),
  };
  final all = [
    ...whole.map(tail).nonNulls,
    ...server,
  ].where((c) => c.text.isNotEmpty && seen.add(c.text));
  return [
    for (final candidate in byScore(all, (c) => '$start${c.text}'))
      _Choice(candidate.text, about: candidate.about, used: true),
  ];
}

/// Leaves hidden files out until a dot asks for them.
Iterable<Candidate> _visible(Iterable<Candidate> files, String typed) {
  final at = typed.lastIndexOf('/') + 1;
  if (typed.startsWith('.', at)) return files;
  return files.where((f) => f.text.length <= at || !f.text.startsWith('.', at));
}

/// Files the command is made for first, then directories one may be in.
Iterable<Candidate> _preferred(
  Iterable<Candidate> candidates,
  Set<String> extensions,
) {
  if (extensions.isEmpty) return candidates;
  bool wanted(Candidate c) => extensions.contains(c.text.split('.').last);
  bool directory(Candidate c) => c.text.endsWith('/');
  return [
    ...candidates.where(wanted),
    ...candidates.where((c) => !wanted(c) && directory(c)),
    ...candidates.where((c) => !wanted(c) && !directory(c)),
  ];
}

/// The [choices] that match the word being typed, as what to type for each.
List<CommandSuggestion> _words(
  CompletionPosition position,
  List<_Choice> choices,
  HostRules rules,
  int limit,
) {
  final last = position.word;
  final word = last.plainTail;
  bool matches(String text, _Match match) => switch (match) {
    _Match.exact => rules.starts(text, word),
    _Match.caseless => text.toLowerCase().startsWith(word.toLowerCase()),
    _Match.typo => isNearPrefix(word.toLowerCase(), text.toLowerCase()),
  };
  for (final match in [
    _Match.exact,
    if (!rules.windows && last.quote == null) _Match.caseless,
    if (last.quote == null) _Match.typo,
  ]) {
    final typo = match == _Match.typo;
    final result = <CommandSuggestion>[];
    final seen = <String>{};
    for (final choice in choices) {
      if (result.length >= (typo ? _kTypoMatches : limit)) break;
      final text = choice.text;
      if (_hasControl(text)) continue;
      if (!matches(text, match) || (choice.run && typo)) continue;
      if (rules.same(text, word) && !choice.run) continue;
      final label = choice.run ? './$text' : text;
      if (!seen.add(label)) continue;
      final open =
          rules.isDirectory(text) || text.endsWith('=') || text.endsWith(':');
      final rewrite = choice.run || match != _Match.exact;
      final close = open ? '' : '${rewrite ? '' : last.quote ?? ''} ';
      result.add(
        CommandSuggestion(
          label: label,
          insert: rewrite
              ? '${choice.run ? './' : ''}${rules.escape(text)}$close'
              : '${rules.escape(text.substring(word.length), quote: last.quote)}'
                    '$close',
          erase: choice.run
              ? last.raw.length
              : rewrite
              ? last.rawTail.length
              : 0,
          kind: SuggestionKind.word,
          about: choice.about,
        ),
      );
    }
    if (result.isNotEmpty) return result;
  }
  return const [];
}

/// Whether the last word of the line is itself something known - a command
/// typed out in full, something the specs or the host offered for it (a
/// directory with or without its slash), or an option. Only after such a
/// word is the next one worth suggesting: a word typed short of what was
/// offered for it, and left there, is not a command whose arguments anyone
/// can guess.
bool isKnownWord(
  CompletionPosition position,
  HostCompletionData data, {
  required CommandUsage usage,
  CommandSpecs? specs,
  HostAnswer? answer,
}) {
  final rules = position.rules;
  final word = position.word.plainTail;
  final whole = position.word.plain;
  if (whole.isEmpty || whole.startsWith('-')) return true;
  if (position.variable != null || position.role == WordRole.free) return true;
  bool matches(String w, String typed) =>
      rules.same(w, typed) ||
      (rules.isDirectory(w) && rules.same(w.substring(0, w.length - 1), typed));
  if (position.known.any((c) => matches(c.text, whole)) ||
      (answer != null &&
          (answer.live.any(
                (c) => matches('${position.prefix}${c.text}', whole),
              ) ||
              answer.server.any((c) => matches(c.text, word))))) {
    return true;
  }
  if (!position.isCommand) {
    return usage.words(position.usagePlace, times: 2).contains(whole);
  }
  return (specs?.knows(whole) ?? false) ||
      data.commands.any((c) => rules.same(c, whole)) ||
      shellBuiltins.contains(whole) ||
      usage.words(position.usagePlace).contains(whole);
}

/// Per host: what the probe found plus what was typed since, read again
/// once it is [freshFor] old so a program installed since shows up. A failed
/// probe is cached as empty for [retryAfter] rather than retried on every
/// keystroke.
class HostCompletionCache {
  static final _hosts = <String, _CacheEntry>{};

  static const freshFor = Duration(hours: 1);

  static const retryAfter = Duration(minutes: 1);

  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  /// The host's data. The same future while it is fresh, a new one once it
  /// is not; the new one keeps what the old one remembered.
  static Future<HostCompletionData> load(
    String hostKey,
    Future<Uint8List> Function(String command) run, {
    bool windows = false,
  }) {
    final entry = _hosts[hostKey];
    if (entry != null && !entry.isStale(now())) return entry.data;
    final previous = entry?.data;
    final next = _CacheEntry();
    next.data = () async {
      HostCompletionData data;
      try {
        final output = await run(
          windows ? powerShellProbeCommand() : probeCommand(),
        ).timeout(const Duration(seconds: 15));
        data = parseProbe(output);
      } catch (_) {
        data = HostCompletionData.empty;
        next.failed = true;
      }
      if (previous != null) data.carryOver(await previous);
      next.loadedAt = now();
      return data;
    }();
    _hosts[hostKey] = next;
    return next.data;
  }

  @visibleForTesting
  static void clear() => _hosts.clear();
}

class _CacheEntry {
  late final Future<HostCompletionData> data;

  /// Null while the probe is running: a running one is never stale.
  DateTime? loadedAt;

  var failed = false;

  bool isStale(DateTime now) {
    final at = loadedAt;
    if (at == null) return false;
    return now.difference(at) >=
        (failed
            ? HostCompletionCache.retryAfter
            : HostCompletionCache.freshFor);
  }
}

/// Suggestions for one session's command line, kept in [suggestions].
///
/// Fed the line on every change; history and command names answer at once,
/// the host's own completion after a pause and one round trip - no pause
/// once a word is ended or a directory entered, when what to ask is already
/// certain.
class CommandCompletion {
  CommandCompletion({
    required this.hostKey,
    required this.run,
    required this.windows,
    required this.location,
    Future<CommandSpecs>? specs,
  }) {
    specs?.then((loaded) {
      _specs = loaded;
      _rankedFor = null;
      if (!_disposed) _publish();
    });
  }

  final String hostKey;

  final Future<Uint8List> Function(String command) run;

  /// Whether the host is Windows, where PowerShell answers instead of sh.
  final bool Function() windows;

  /// Where the shell is: on Unix the file the agent records it in, relative
  /// to home; on Windows the directory itself, as the prompt last reported.
  final String? Function() location;

  final suggestions = ValueNotifier<List<CommandSuggestion>>(const []);

  static const _fetchDelay = Duration(milliseconds: 200);

  /// Host answers kept for one line, so going back over a word asks nothing
  /// again.
  static const _kAnswersKept = 16;

  Future<HostCompletionData>? _loading;
  HostCompletionData? _data;
  CommandSpecs _specs = CommandSpecs.none;
  List<String> _ranked = const [];
  CommandUsage? _here;
  Object? _rankedFor;

  String? _line;
  final _answers = <String, HostAnswer>{};
  String? _pendingKey;
  Timer? _fetchTimer;
  var _disposed = false;

  /// The directory the host last said it completed in, which is where a
  /// command submitted now runs.
  String? _directory;

  /// The last line published that did not end in a space, and whether its
  /// last word was known not to be a command, file or option the host knows.
  /// After such a word and a space, no files or arguments are offered: what
  /// follows an unknown word is a guess. History that matches the line still
  /// is.
  String? _lastWordLine;
  var _lastWordUnknown = false;

  /// Feeds a new line to publish suggestions for.
  ///
  /// A new line may be in another directory, so a blank or missing one drops
  /// whatever was fetched for the last one.
  void update(String? line) {
    if (line == _line) return;
    _line = line;
    if (line == null || line.trim().isEmpty) _answers.clear();
    if (line == null) {
      _fetchTimer?.cancel();
      suggestions.value = const [];
      return;
    }
    _ensureLoaded();
    _publish();
    _fetchTimer?.cancel();
    _fetchTimer = Timer(
      _endsWord(line) ? Duration.zero : _fetchDelay,
      _fetchAnswer,
    );
  }

  void remember(String command) {
    final directory = windows() ? location() : _directory;
    _ensureLoaded().then((data) {
      data.remember(command, directory: directory);
      _rankedFor = null;
    });
  }

  /// The cache's data for the host, asked again on every call so data read
  /// again once stale replaces what this session holds.
  Future<HostCompletionData> _ensureLoaded() {
    final loading = HostCompletionCache.load(hostKey, run, windows: windows());
    if (identical(loading, _loading)) return loading;
    _loading = loading;
    loading.then((data) {
      if (!identical(loading, _loading)) return;
      _data = data;
      _rankedFor = null;
      if (!_disposed) _publish();
    });
    return loading;
  }

  bool _endsWord(String line) =>
      line.endsWith(' ') ||
      line.endsWith('/') ||
      line.endsWith('=') ||
      (windows() && line.endsWith('\\'));

  /// Recomputes and republishes [suggestions] for the current line.
  ///
  /// Whether the last word is unknown is only settled once it is certain:
  /// the host's data has been read, and its answer for this word is in, or
  /// none is coming. A space typed before then is not held against the word.
  void _publish() {
    final line = _line;
    if (line == null || _disposed) return;
    final data = _data ?? HostCompletionData.empty;
    final directory = windows() ? location() : _directory;
    final rankedFor = (data, data.history.length, directory);
    if (rankedFor != _rankedFor) {
      final here = data.ranIn(directory);
      _ranked = rankHistory(data.history, here: here);
      _here = here.isEmpty ? null : (CommandUsage(_specs)..addAll(here));
      _rankedFor = rankedFor;
    }
    final position = _positionOf(line, data);
    final answer = _answers[position.key];
    final usage = data.usage(_specs);
    final next = suggest(
      line,
      data,
      ranked: _ranked,
      answer: answer,
      specs: _specs,
      usage: usage,
      here: _here,
      position: position,
      afterUnknown: _afterUnknownWord(line),
    );
    if (!line.endsWith(' ')) {
      _lastWordLine = line;
      final settled = _data != null && (answer != null || !position.asksHost);
      _lastWordUnknown =
          settled &&
          !isKnownWord(
            position,
            data,
            usage: usage,
            specs: _specs,
            answer: answer,
          );
    }
    if (!listEquals(next, suggestions.value)) suggestions.value = next;
  }

  CompletionPosition _positionOf(String line, HostCompletionData data) =>
      CompletionPosition.read(line, specs: _specs, engine: data.engine);

  bool _afterUnknownWord(String line) =>
      _lastWordUnknown &&
      line.endsWith(' ') &&
      line.trimRight() == _lastWordLine;

  /// Asks the host what could go at the cursor, once [_fetchDelay] after the
  /// last [update]. A failed or overlong request is just not offered.
  Future<void> _fetchAnswer() async {
    final line = _line;
    final data = _data;
    if (line == null || data == null || line.trim().isEmpty) return;
    if (_afterUnknownWord(line)) return;
    final position = _positionOf(line, data);
    final key = position.key;
    if (!position.asksHost || _answers.containsKey(key)) return;
    if (key == _pendingKey) return;
    _pendingKey = key;
    try {
      final output = await run(
        data.engine == CompletionEngine.powershell
            ? completeCommand(
                data.engine,
                position.server,
                directory: location(),
              )
            : completeCommand(
                data.engine,
                position.server,
                live: position.live,
                directories: position.directories,
                cwdFile: location(),
                bashCompletionPath: data.bashCompletionPath,
              ),
      ).timeout(const Duration(seconds: 6));
      if (_disposed || _pendingKey != key) return;
      _directory = completionDirectory(output) ?? _directory;
      _answers.remove(key);
      _answers[key] = parseAnswer(output, part: position.live?.part ?? '');
      while (_answers.length > _kAnswersKept) {
        _answers.remove(_answers.keys.first);
      }
      _publish();
    } catch (_) {
    } finally {
      if (_pendingKey == key) _pendingKey = null;
    }
  }

  void dispose() {
    _disposed = true;
    _fetchTimer?.cancel();
    suggestions.dispose();
  }
}
