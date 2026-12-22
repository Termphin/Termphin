import 'package:flutter/services.dart';
import 'package:yaml/yaml.dart';

import 'live_source.dart';

const _kAsset = 'assets/completion/commands.yaml';

/// What can stand in one place of a command: things listed on the host, a
/// fixed list, or whatever the host's own completion says.
class ArgumentSpec {
  const ArgumentSpec({
    this.sources = const [],
    this.values = const [],
    this.extensions = const {},
    this.server = false,
    this.names = false,
  });

  static const none = ArgumentSpec();

  static const askServer = ArgumentSpec(server: true);

  final List<LiveSource> sources;

  final List<String> values;

  /// Files with these come first.
  final Set<String> extensions;

  /// Whether the host's own completion is asked.
  final bool server;

  /// Whether another command goes here, as after `man`.
  final bool names;

  /// Reads the notation described at the top of `commands.yaml`.
  factory ArgumentSpec.parse(String text) {
    if (text.startsWith('=')) {
      return ArgumentSpec(values: text.substring(1).split('|'));
    }
    final sources = <LiveSource>[];
    final extensions = <String>{};
    var server = false;
    var names = false;
    for (final part in text.split(',')) {
      final [label, ...rest] = part.trim().split(':');
      switch (label) {
        case 'none':
          break;
        case 'server':
          server = true;
        case 'command':
          names = true;
        default:
          final source = LiveSource.byLabel[label];
          if (source == null) throw FormatException('No source $label.');
          sources.add(source);
          if (rest.isNotEmpty) extensions.addAll(rest.first.split('|'));
      }
    }
    return ArgumentSpec(
      sources: sources,
      extensions: extensions,
      server: server,
      names: names,
    );
  }
}

class OptionSpec {
  const OptionSpec({required this.names, this.about, this.value});

  /// The short one first where there is one.
  final List<String> names;

  final String? about;

  /// What follows the option, or null when it takes nothing.
  final ArgumentSpec? value;
}

/// A command, or a subcommand of one.
class CommandSpec {
  CommandSpec({
    this.about,
    this.subcommands = const {},
    this.options = const [],
    this.args,
  });

  final String? about;

  final Map<String, CommandSpec> subcommands;

  final List<OptionSpec> options;

  /// One for each argument, the last one repeating. Null when nothing is
  /// known about them.
  final List<ArgumentSpec>? args;

  OptionSpec? option(String name) =>
      options.where((o) => o.names.contains(name)).firstOrNull;

  /// A plain string is a command that takes nothing.
  factory CommandSpec.parse(Object? node) {
    if (node is! YamlMap) {
      return CommandSpec(
        about: node?.toString(),
        args: const [ArgumentSpec.none],
      );
    }
    final args = node['args'];
    return CommandSpec(
      about: node['about']?.toString(),
      subcommands: {
        for (final MapEntry(:key, :value)
            in (node['subcommands'] as YamlMap? ?? YamlMap()).entries)
          '$key': CommandSpec.parse(value),
      },
      options: [
        for (final MapEntry(:key, :value)
            in (node['options'] as YamlMap? ?? YamlMap()).entries)
          OptionSpec(
            names: '$key'.split(', '),
            about: value is YamlMap ? '${value['about']}' : '$value',
            value: value is YamlMap && value['value'] != null
                ? ArgumentSpec.parse('${value['value']}')
                : null,
          ),
      ],
      args: switch (args) {
        null => null,
        YamlList() => [for (final arg in args) ArgumentSpec.parse('$arg')],
        _ => [ArgumentSpec.parse('$args')],
      },
    );
  }
}

/// Where the last word of a command stands, by its spec.
class SpecPlace {
  const SpecPlace({
    required this.path,
    this.spec,
    this.argument,
    this.option,
    this.composeOptions = const [],
    this.directories = const [],
  });

  /// The command and the subcommands on the line: `docker compose up`.
  final String path;

  /// The spec [path] leads to, or null for a command nothing is known of.
  final CommandSpec? spec;

  /// What goes here, or null where a subcommand does.
  final ArgumentSpec? argument;

  /// The option whose value this is.
  final String? option;

  /// The files and profiles compose was given.
  final List<String> composeOptions;

  /// Where `git -C` and `make -C` go first.
  final List<String> directories;
}

/// What the app knows about commands by itself, from `commands.yaml`: enough
/// to answer at once, and on a host with no completion of its own.
class CommandSpecs {
  CommandSpecs._(this._commands, this._like);

  factory CommandSpecs.parse(String yaml) {
    final doc = loadYaml(yaml) as YamlMap;
    return CommandSpecs._(
      {
        for (final MapEntry(:key, :value)
            in (doc['commands'] as YamlMap).entries)
          '$key': CommandSpec.parse(value),
      },
      {
        for (final MapEntry(:key, :value) in (doc['like'] as YamlMap).entries)
          '$key': '$value'.split(' '),
      },
    );
  }

  static final none = CommandSpecs._(const {}, const {});

  static Future<CommandSpecs>? _loading;

  /// The bundled specs, read once. Without them autocomplete still has the
  /// host and history, so a failure is no more than [none].
  static Future<CommandSpecs> load() => _loading ??= () async {
    try {
      return CommandSpecs.parse(await rootBundle.loadString(_kAsset));
    } catch (_) {
      return none;
    }
  }();

  final Map<String, CommandSpec> _commands;

  final Map<String, List<String>> _like;

  bool knows(String name) =>
      _commands.containsKey(name) || _like.containsKey(name);

  /// The words [name] stands for: itself, or the command it is completed as.
  List<String> resolve(String name) => _like[name] ?? [name];

  String? about(String name) => _spec(resolve(name))?.about;

  CommandSpec? _spec(List<String> path) {
    CommandSpec? spec = _commands[path.first];
    for (final word in path.skip(1)) {
      spec = spec?.subcommands[word];
    }
    return spec;
  }

  /// Finds the place of the word after [words], the command's name first and
  /// the word being typed left out.
  SpecPlace place(List<String> words) {
    final path = resolve(words.first).toList();
    var spec = _spec(path);
    final compose = <String>[];
    final directories = <String>[];
    var argument = 0;
    String? pending;
    ArgumentSpec? pendingValue;
    for (final word in words.skip(1)) {
      if (pending != null) {
        if (path.length == 2 &&
            path[1] == 'compose' &&
            const {'-f', '--file', '--profile'}.contains(pending)) {
          compose.addAll([pending, word]);
        }
        if (pending == '-C' && const {'git', 'make'}.contains(path.first)) {
          directories.add(word);
        }
        pending = null;
        continue;
      }
      if (word.startsWith('-') && word.length > 1) {
        final value = spec?.option(word)?.value;
        if (value != null) {
          pending = word;
          pendingValue = value;
        }
        continue;
      }
      final next = argument == 0 ? spec?.subcommands[word] : null;
      if (next != null) {
        path.add(word);
        spec = next;
      } else {
        argument++;
      }
    }

    final args = spec?.args;
    return SpecPlace(
      path: path.join(' '),
      spec: spec,
      option: pending,
      composeOptions: compose,
      directories: directories,
      argument: pending != null
          ? pendingValue
          : args != null && args.isNotEmpty
          ? args[argument < args.length ? argument : args.length - 1]
          : spec == null
          ? ArgumentSpec.askServer
          : spec.subcommands.isNotEmpty && argument == 0
          ? null
          : ArgumentSpec.askServer,
    );
  }
}
