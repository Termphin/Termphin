import '../realtime/presence_state.dart';
import '../settings/setting.dart';

/// Whether the on-screen keyboard suggests, corrects and takes swipes while
/// an AI agent has the terminal, as it does in any text field. A shell gets
/// the plain one either way: no dictionary knows its commands.
final Setting<bool> agentKeyboardSetting = Setting.boolean(
  'agent_keyboard_enabled',
  fallback: true,
);

/// The program that has the terminal: its name, empty for the shell, and
/// whether it reported itself as an agent does, over OSC 7501.
typedef FrontProgram = ({String name, bool reports});

/// Reads the agent's `5387;termphin-program;<name>[;agent]` marker, sent on
/// every attach and change since 0.26.1; null for any other payload. In tmux
/// it names the program in the active pane.
FrontProgram? frontProgramFrom(String payload) {
  const prefix = '5387;termphin-program;';
  if (!payload.startsWith(prefix)) return null;
  final [name, ...rest] = payload.substring(prefix.length).split(';');
  return (name: name, reports: rest.contains('agent'));
}

/// Programs with a prompt of their own that takes no shell commands.
const _interpreters = {
  'python', 'python2', 'python3', 'ipython', 'ipython3', 'bpython', //
  'node', 'deno', 'bun', 'irb', 'php', 'lua', 'luajit', 'ghci', 'iex', 'erl',
  'r', 'julia', 'scala', 'sbt', 'jshell', 'psql', 'mysql', 'mariadb',
  'sqlite3', 'mongosh', 'redis-cli', 'valkey-cli', 'gdb', 'lldb', 'bc',
};

/// Whether [program] is an AI agent: one known by name, which may carry a
/// subcommand - `codex resume` - or one that says so itself.
bool isAgentInFront(FrontProgram? program) =>
    program != null &&
    (program.reports || isAgentProgram(program.name.split(' ').first));

/// Whether what is typed at [program] is known to be no shell command. A
/// program nobody listed may well be a shell of some kind - `ssh`, `docker
/// exec`, `nix develop` - so it does not count.
bool takesNoCommands(FrontProgram? program) =>
    isAgentInFront(program) ||
    (program != null && _interpreters.contains(program.name.toLowerCase()));
