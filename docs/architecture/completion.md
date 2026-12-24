# Autocomplete

What is offered as a command is typed. It lives in `lib/services/completion/`.

| File | What it does |
|---|---|
| `command_line_reader.dart` | Reads the line at the prompt off the screen |
| `shell_command.dart` | `ShellLine.parse`: the commands on a line, the one being typed, and what its last word is there for (`WordRole`) |
| `shell_words.dart` | The last word, unquoted, and quoting it again |
| `command_specs.dart` | `assets/completion/commands.yaml`: what is known of a command without the host |
| `completion_position.dart` | Who can say what goes at the cursor: the specs, a `LiveSource`, or the host's own completion |
| `live_source.dart` | Services, containers, branches, files ... each listed by a few lines of `sh` |
| `remote_completion.dart` | The probe, the scripts sent to a host and reading their answers |
| `command_usage.dart` | Which words were used where, from history |
| `command_completion.dart` | `suggest` puts it together and ranks it; `CommandCompletion` runs it for a session |

`lib/widgets/terminal/command_suggestion_popup.dart` shows it by the line.

## Who is asked

The specs answer at once, on any host. What only the host knows comes from a
`LiveSource`, not from bash-completion: that one takes seconds to list the
services of a machine with many, and Alpine or a Mac may not have it. The
host's own completion (bash, fish) is asked about commands without a spec and
about long options. Windows has no `sh`, so PowerShell's `TabExpansion2`
answers there in place of the live sources.

A script never holds typed text as code: every value goes through base64, and
`live_source_test.dart` runs lines that would leave a file behind if one did.
Scripts only read. They ask for the names of environment variables, never
their values.

One answer serves a whole word: `CompletionPosition.key` holds the word only
up to its last slash, and the rest is narrowed on the device.

## What is offered

- One whole command from history first, then words, then more whole commands.
- Words by how often and how lately they were used in the same place, with
  what was used in this directory above all, then in the order of the specs.
- Nothing after a word nobody knows, and no list of files for a command
  nobody knows until a letter is typed: a wrong guess is worse than none.
- With no match at all, past commands with the typed text anywhere in them,
  in place of the line.
- Nothing with a control character in it: a file name may hold one, and typed
  at a prompt it is a key pressed, Ctrl+O running the line.
- A command whose name the host does not have is remembered only the second
  time: once is a typo.

## Adding a command

Add it to `commands.yaml`; the format is described at its top. Order matters:
the first three are what a phone shows before there is history. A new kind of
thing to list is a new `LiveSource`. Pin what a line should offer in
`autocomplete_lines_test.dart`.

## Known limits

Nothing is offered to an AI agent or an interpreter the session's agent names
as the program in front (`takesNoCommands`). One it does not know, or any
without the agent on the server, has its prompt read as a shell's. Nothing is offered on the
alternate screen, which includes tmux, and after `ssh` to another machine the
first one is still the one asked. A session without the agent is taken to be
in the home directory.
