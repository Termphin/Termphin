import 'dart:math' as math;

import 'command_specs.dart';
import 'remote_completion.dart' show looksSecret;
import 'shell_command.dart';

/// How often and how lately each word was used in each place of a command,
/// read from history: after `git checkout`, `main` most of all.
class CommandUsage {
  CommandUsage(this.specs);

  final CommandSpecs specs;

  final _places = <String, Map<String, _Use>>{};

  var _clock = 0;

  /// The place of the word being typed at the end of [command], as a key for
  /// [score] and [words].
  static String placeOf(ShellCommand command, CommandSpecs specs) {
    if (command.words.length <= 1) return _commandPlace(command);
    final typed = command.words.last.plain;
    final place = specs.place([
      for (final word in command.words.take(command.words.length - 1))
        word.plain,
    ]);
    return _argumentPlace(place, typed);
  }

  static String _commandPlace(ShellCommand command) =>
      '$plainCommand${command.after}';

  /// The place of a command's name on a line of its own.
  static const plainCommand = '\u0000';

  static String _argumentPlace(SpecPlace place, String word) {
    if (place.option != null) return '${place.path} ${place.option}';
    if (word.startsWith('-')) return '${place.path} -';
    return place.path;
  }

  void addAll(Iterable<String> history) => history.forEach(add);

  void add(String line) {
    _clock++;
    for (final command in ShellLine.parse(line).commands) {
      if (command.name.isEmpty) continue;
      _count(_commandPlace(command), command.name);
      final words = [for (final word in command.words) word.plain];
      for (var i = 1; i < words.length && i <= _kArguments; i++) {
        final word = command.words[i];
        if (word.redirect || word.dynamic || word.plain.isEmpty) continue;
        _count(
          _argumentPlace(specs.place(words.sublist(0, i)), word.plain),
          word.plain,
        );
      }
    }
  }

  /// Arguments past this many say little about the next one.
  static const _kArguments = 8;

  void _count(String place, String word) {
    word = _bare(word);
    if (word.length > 80 || word.contains('\n') || looksSecret(word)) return;
    (_places[place] ??= {}).update(
      word,
      (use) => use..again(_clock),
      ifAbsent: () => _Use(_clock),
    );
  }

  /// A directory is the same one with its slash and without.
  static String _bare(String word) => word.length > 1 && word.endsWith('/')
      ? word.substring(0, word.length - 1)
      : word;

  /// Higher for a word used more, and more lately. Nought for one never used.
  double score(String place, String word) {
    final use = _places[place]?[_bare(word)];
    if (use == null) return 0;
    final age = _clock - use.last;
    return math.log(use.count + 1) / (1 + age / 200);
  }

  /// The words used in [place] at least [times] times, best first.
  List<String> words(String place, {int times = 1}) {
    final uses = _places[place];
    if (uses == null) return const [];
    final words = [
      for (final MapEntry(:key, :value) in uses.entries)
        if (value.count >= times) (key, score(place, key)),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final (word, _) in words) word];
  }
}

class _Use {
  _Use(this.last);

  var count = 1;

  int last;

  void again(int now) {
    count++;
    last = now;
  }
}
