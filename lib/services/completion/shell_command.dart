/// One word of a command line, as typed ([raw]) and as the program would get
/// it ([plain]).
class ShellWord {
  const ShellWord({
    required this.raw,
    required this.plain,
    this.redirect = false,
    this.dynamic = false,
  });

  final String raw;

  final String plain;

  /// Whether the word is where a `>` or `<` points, not an argument.
  final bool redirect;

  /// Whether a command substitution is part of the word, so what it stands
  /// for is not known here.
  final bool dynamic;
}

/// What the word at the end of the line is there for.
enum WordRole {
  /// The name of a command, or a file to run.
  command,

  /// An argument or option of the command.
  argument,

  /// The file a `>` or `<` points to.
  redirect,

  /// Nothing worth guessing: a comment, a here-document's delimiter, the
  /// name of a loop's variable.
  free,
}

/// One simple command of a line - what stands between two pipes, `&&` or
/// `;` - without what goes before its name: `sudo -u www`, `FOO=1`, `then`.
class ShellCommand {
  const ShellCommand({
    required this.start,
    required this.words,
    required this.role,
    required this.after,
  });

  /// Where in the line the command's name begins, or would.
  final int start;

  /// The command's name and its arguments, the one being typed last. An
  /// empty last one means the line ends in a blank.
  final List<ShellWord> words;

  /// What the last of [words] is there for.
  final WordRole role;

  /// What the command follows: `|`, the wrapper it runs under (`sudo`), or
  /// nothing.
  final String after;

  String get name => words.isEmpty ? '' : words.first.plain;
}

/// A command line read as a POSIX shell reads it, or with [posix] false as
/// PowerShell does: a backslash is a character like any other there.
class ShellLine {
  ShellLine._(this.commands, this.current, this.directories, this.assigned);

  /// Every command on the line, the unfinished one included.
  final List<ShellCommand> commands;

  /// The command being typed: the innermost one still open at the end.
  final ShellCommand current;

  /// Where the commands before [current] `cd` to, in order. It runs there,
  /// not where the shell is now.
  final List<String> directories;

  /// Variables given a value on the line, `for` and `NAME=` alike.
  final Set<String> assigned;

  static ShellLine parse(String line, {bool posix = true}) =>
      _LineReader(line, posix).read();
}

/// A command as it is read: [ShellCommand] before its wrappers are cut off.
class _Open {
  _Open(this.start, this.after);

  final int start;

  final String after;

  final words = <({int start, ShellWord word})>[];
}

/// What a `(`, `$(` or backtick interrupted, taken up again once it closes.
class _Frame {
  _Frame(this.command, this.closer, this.quote, this.word);

  final _Open command;

  final String closer;

  final String? quote;

  final _WordBuilder? word;
}

class _WordBuilder {
  _WordBuilder(this.start, {required this.redirect});

  final int start;

  final bool redirect;

  final plain = StringBuffer();

  var isDynamic = false;
}

enum _Redirect { none, file, delimiter }

class _LineReader {
  _LineReader(this.line, this.posix);

  final String line;

  final bool posix;

  final _done = <ShellCommand>[];
  final _directories = <String>[];
  final _assigned = <String>{};
  final _frames = <_Frame>[];

  var _command = _Open(0, '');
  _WordBuilder? _word;
  String? _quote;
  var _redirect = _Redirect.none;
  var _free = false;

  ShellLine read() {
    var i = 0;
    while (i < line.length) {
      i += _step(i);
      if (_free) break;
    }
    final current = _close(line.length, open: true);
    return ShellLine._([..._done, current], current, _directories, _assigned);
  }

  String _at(int i) => i >= 0 && i < line.length ? line[i] : '';

  _WordBuilder _wordAt(int i) =>
      _word ??= _WordBuilder(i, redirect: _redirect != _Redirect.none);

  /// Reads what starts at [i] and returns how many characters it took.
  int _step(int i) {
    final c = line[i];
    final next = _at(i + 1);

    if (_quote == "'") {
      if (c == "'") {
        _quote = null;
      } else {
        _word!.plain.write(c);
      }
      return 1;
    }
    if (c == (posix ? r'\' : '`')) {
      final word = _wordAt(i);
      if (_quote == '"' && posix && !r'$`"\'.contains(next)) {
        word.plain.write(c);
      }
      word.plain.write(next);
      return 2;
    }
    if (c == r'$' && next == '(') {
      _wordAt(i).isDynamic = true;
      _enter(i + 2, ')');
      return 2;
    }
    if (posix && c == '`') {
      if (_frames.lastOrNull?.closer == '`') {
        _leave(i);
      } else {
        _wordAt(i).isDynamic = true;
        _enter(i + 1, '`');
      }
      return 1;
    }
    if (_quote == '"') {
      if (c == '"') {
        _quote = null;
      } else {
        _word!.plain.write(c);
      }
      return 1;
    }

    switch (c) {
      case "'" || '"':
        _wordAt(i);
        _quote = c;
        return 1;
      case ' ' || '\t':
        _endWord(i);
        return 1;
      case '\n' || ';':
        _separate(i, 1, '');
        return 1;
      case '(':
        _endWord(i);
        _enter(i + 1, ')');
        return 1;
      case ')':
        if (_frames.lastOrNull?.closer == ')') {
          _leave(i);
        } else {
          _separate(i, 1, '');
        }
        return 1;
      case '|':
        final length = next == '|' || next == '&' ? 2 : 1;
        _separate(i, length, next == '|' ? '' : '|');
        return length;
      case '&' when next == '>':
        _endWord(i);
        return 1;
      case '&':
        final length = next == '&' ? 2 : 1;
        _separate(i, length, '');
        return length;
      case '>' || '<':
        return _readRedirect(i, c);
      case '#' when _word == null:
        _free = true;
        return 1;
    }
    _wordAt(i).plain.write(c);
    return 1;
  }

  /// `>`, `>>`, `2>`, `<`, `<<`, and `>&2`, whose target is no file.
  int _readRedirect(int i, String c) {
    final word = _word;
    if (word != null && RegExp(r'^\d+$').hasMatch(word.plain.toString())) {
      _word = null;
    } else {
      _endWord(i);
    }
    var length = 1;
    while (_at(i + length) == c) {
      length++;
    }
    if (_at(i + length) == '(') {
      _wordAt(i).isDynamic = true;
      _enter(i + length + 1, ')');
      return length + 1;
    }
    _redirect = c == '<' && length > 1 ? _Redirect.delimiter : _Redirect.file;
    if (_at(i + length) == '&') {
      _redirect = _Redirect.delimiter;
      length++;
    } else if (_at(i + length) == '|') {
      length++;
    }
    return length;
  }

  void _endWord(int end) {
    final word = _word;
    if (word == null) return;
    _command.words.add((
      start: word.start,
      word: ShellWord(
        raw: line.substring(word.start, end),
        plain: word.plain.toString(),
        redirect: word.redirect,
        dynamic: word.isDynamic,
      ),
    ));
    _word = null;
    _redirect = _Redirect.none;
  }

  void _separate(int at, int length, String after) {
    _done.add(_close(at));
    _command = _Open(at + length, after);
  }

  void _enter(int start, String closer) {
    _frames.add(_Frame(_command, closer, _quote, _word));
    _command = _Open(start, '');
    _word = null;
    _quote = null;
    _redirect = _Redirect.none;
  }

  void _leave(int at) {
    _done.add(_close(at));
    final frame = _frames.removeLast();
    _command = frame.command;
    _quote = frame.quote;
    _word = frame.word;
  }

  /// Ends the command being read at [end]. With [open] it is the one being
  /// typed: its last word is unfinished, or empty after a blank.
  ShellCommand _close(int end, {bool open = false}) {
    final delimiter = _redirect == _Redirect.delimiter;
    final toFile = _redirect != _Redirect.none;
    _endWord(end);
    final all = _command.words;
    if (open && (all.isEmpty || _endsBlank(all.last, end))) {
      all.add((
        start: end,
        word: ShellWord(raw: '', plain: '', redirect: toFile),
      ));
    }
    final (skipped, after) = _wrappers(all, open: open);
    final kept = all.sublist(skipped);
    final words = [for (final entry in kept) entry.word];
    final arguments = [
      for (final (i, word) in words.indexed)
        if (!word.redirect || (open && i == words.length - 1)) word,
    ];
    final last = arguments.lastOrNull;
    final name = arguments.firstOrNull?.plain ?? '';
    final loop = const {'for', 'select', 'case', 'function'}.contains(name);
    if (loop && arguments.length > 1) _assigned.add(arguments[1].plain);
    if (!open && name == 'cd') {
      final target = arguments
          .skip(1)
          .where((w) => !w.plain.startsWith('-'))
          .firstOrNull;
      if (target != null && !target.dynamic) _directories.add(target.plain);
    }
    return ShellCommand(
      start: kept.isEmpty ? end : kept.first.start,
      words: arguments,
      after: after ?? _command.after,
      role: switch (last) {
        _ when _free || delimiter => WordRole.free,
        ShellWord(redirect: true) => WordRole.redirect,
        ShellWord(dynamic: true) => WordRole.free,
        _ when arguments.length <= 1 => WordRole.command,
        _ when loop && !arguments.any((w) => w.plain == 'in') => WordRole.free,
        _ => WordRole.argument,
      },
    );
  }

  /// Whether the line went on past [last] with a blank before it reached
  /// [end]. A word ends where its text does, so anything left over is blank.
  bool _endsBlank(({int start, ShellWord word}) last, int end) =>
      last.start + last.word.raw.length < end;

  static const _keywords = {
    'if', 'then', 'else', 'elif', 'do', 'while', 'until', '!', '{', 'time', //
  };

  static final _assignment = RegExp(r'^([A-Za-z_]\w*)\+?=');

  /// How many of [words] go before the command's name, and the wrapper it
  /// runs under when there is one. The word being typed is never skipped,
  /// and neither is a wrapper given an option still being typed: `sudo -` is
  /// about sudo.
  (int, String?) _wrappers(
    List<({int start, ShellWord word})> words, {
    required bool open,
  }) {
    final limit = open ? words.length - 1 : words.length;
    var at = 0;
    String? wrapper;
    while (at < limit) {
      final word = words[at].word;
      if (word.redirect) break;
      final assignment = _assignment.firstMatch(word.raw);
      if (assignment != null) {
        _assigned.add(assignment.group(1)!);
        at++;
        continue;
      }
      if (_keywords.contains(word.raw)) {
        at++;
        continue;
      }
      final valued = _wrapperOptions[word.raw];
      if (valued == null) break;
      var next = at + 1;
      while (next < limit && words[next].word.raw.startsWith('-')) {
        next += valued.contains(words[next].word.raw) ? 2 : 1;
      }
      if (word.raw == 'timeout') next++;
      if (next > limit) break;
      if (next >= words.length) break;
      if (open && next == limit && words[limit].word.raw.startsWith('-')) {
        break;
      }
      wrapper = word.raw;
      at = next;
    }
    return (at, wrapper);
  }

  /// Commands that run another one, with those of their options that take the
  /// next word.
  static const _wrapperOptions = <String, Set<String>>{
    'sudo': {'-u', '-g', '-h', '-p', '-C', '-D', '-R', '-T'},
    'doas': {'-u', '-C'},
    'env': {'-u', '-C', '-S'},
    'nohup': {},
    'nice': {'-n'},
    'ionice': {'-c', '-n'},
    'exec': {'-a'},
    'command': {},
    'builtin': {},
    'setsid': {},
    'stdbuf': {'-i', '-o', '-e'},
    'timeout': {'-k', '-s'},
    'watch': {'-n'},
    'xargs': {'-I', '-n', '-P', '-L', '-d', '-a', '-s'},
  };
}

/// The variable being typed at the end of [word], as typed there: `HO` in
/// `$HO` and in `"${HO`. Null when the word does not end in one.
({String name, bool braced})? variableBeingTyped(String raw) {
  final match = RegExp(r'\$(\{?)([A-Za-z_]\w*)$').firstMatch(raw);
  if (match == null) return null;
  var escapes = 0;
  for (var i = match.start - 1; i >= 0 && raw[i] == r'\'; i--) {
    escapes++;
  }
  if (escapes.isOdd) return null;
  final before = raw.substring(0, match.start);
  if (_insideSingleQuotes(before)) return null;
  return (name: match.group(2)!, braced: match.group(1)!.isNotEmpty);
}

bool _insideSingleQuotes(String text) {
  String? quote;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (c == r'\' && quote != "'") {
      i++;
    } else if (quote == null && (c == "'" || c == '"')) {
      quote = c;
    } else if (c == quote) {
      quote = null;
    }
  }
  return quote == "'";
}
