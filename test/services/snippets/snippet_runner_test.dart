import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/remote_shell.dart';
import 'package:termphin/services/snippets/snippet_runner.dart';

/// Decodes the script body that a staged execution ships to the host.
String stagedScript(String setupCommand) {
  final start = setupCommand.indexOf("'") + 1;
  final end = setupCommand.indexOf("'", start);
  return utf8.decode(base64Decode(setupCommand.substring(start, end)));
}

void main() {
  group('prepareSnippetExecution', () {
    test('sends a plain single-line command straight to the terminal', () {
      final execution = prepareSnippetExecution(
        command: 'uptime',
        shellType: RemoteShellType.unix,
      );
      expect(execution.setupCommands, isEmpty);
      expect(execution.terminalInput, 'uptime\r');
    });

    test('trims trailing whitespace rather than sending a blank line', () {
      final execution = prepareSnippetExecution(
        command: 'uptime\n',
        shellType: RemoteShellType.unix,
      );
      expect(execution.terminalInput, 'uptime\r');
    });

    test('stages a multi-line body and types only a short command', () {
      final execution = prepareSnippetExecution(
        command: 'echo one\necho two',
        shellType: RemoteShellType.unix,
        scriptId: 'abc',
      );
      expect(execution.terminalInput, "sh '/tmp/.termphin-snippet-abc.sh'\r");
      expect(execution.setupCommands.single, isNot(contains('echo one')));
      expect(execution.setupCommands.single, startsWith('printf %s '));
      expect(
        execution.setupCommands.single,
        endsWith("| base64 -d > '/tmp/.termphin-snippet-abc.sh'"),
      );
      expect(
        stagedScript(execution.setupCommands.single),
        contains('echo one\necho two'),
      );
    });

    test('a run id stages even a single line so it can report its status', () {
      final execution = prepareSnippetExecution(
        command: 'uptime',
        shellType: RemoteShellType.unix,
        runId: 'run-1',
        scriptId: 'abc',
      );
      expect(execution.setupCommands, isNotEmpty);
      expect(execution.terminalInput, "sh '/tmp/.termphin-snippet-abc.sh'\r");
    });

    test('the staged script reports its exit status from an EXIT trap', () {
      final execution = prepareSnippetExecution(
        command: 'false',
        shellType: RemoteShellType.unix,
        runId: 'run-1',
      );
      final script = stagedScript(execution.setupCommands.single);
      expect(script, startsWith('trap '));
      expect(script, contains(r'st=$?'));
      expect(script, contains(r'\033]5379;termphin;run-1;%d\007'));
      expect(script, endsWith('false\n'));
    });

    test('the staged script deletes itself on the way out', () {
      final execution = prepareSnippetExecution(
        command: 'echo one\necho two',
        shellType: RemoteShellType.unix,
      );
      final script = stagedScript(execution.setupCommands.single);
      expect(script, contains(r'rm -f "$0"'));
    });

    test('a script with no run id carries no marker plumbing', () {
      final execution = prepareSnippetExecution(
        command: 'echo one\necho two',
        shellType: RemoteShellType.unix,
      );
      expect(
        stagedScript(execution.setupCommands.single),
        isNot(contains('5379')),
      );
    });

    test('marker matches what the output stream is scanned for', () {
      expect(snippetMarker('run-1', 0), ']5379;termphin;run-1;0');
    });

    test('powershell types the body instead of staging it', () {
      final execution = prepareSnippetExecution(
        command: 'Get-Process\nGet-Service',
        shellType: RemoteShellType.powershell,
      );
      expect(execution.setupCommands, isEmpty);
      expect(execution.terminalInput, 'Get-Process\rGet-Service\r');
    });

    test('a windows run is staged and starts from cmd and powershell', () {
      final body = 'Write-Output "zażółć"\n${'Get-Date\n' * 800}exit 3';
      final execution = prepareSnippetExecution(
        command: body,
        shellType: RemoteShellType.powershell,
        runId: 'run-2',
        scriptId: 'abc',
      );
      expect(
        execution.terminalInput,
        startsWith('powershell -NoProfile -ExecutionPolicy Bypass -Command "'),
      );
      expect(execution.terminalInput, isNot(contains(r'$')));
      expect(execution.terminalInput, endsWith('\r'));
      expect('\r'.allMatches(execution.terminalInput), hasLength(1));
      expect(
        execution.setupCommands.every((command) => command.length < 8191),
        isTrue,
      );

      final scripts = [
        for (final command in execution.setupCommands)
          String.fromCharCodes(
            Uint8List.sublistView(
              base64Decode(command.split(' ').last),
            ).buffer.asUint16List(),
          ),
      ];
      final chunk = RegExp(r"AppendAllText\(\$t \+ '\.b64', '([^']+)'\)");
      final staged = [
        for (final script in scripts) chunk.firstMatch(script)?.group(1) ?? '',
      ].join();
      expect(utf8.decode(base64Decode(staged)), body);
      expect(scripts.last, contains(']5379;termphin;run-2;'));
    });

    test('CRLF input is normalized before deciding single vs multi-line', () {
      final execution = prepareSnippetExecution(
        command: 'echo hi\r\n',
        shellType: RemoteShellType.unix,
      );
      expect(execution.setupCommands, isEmpty);
      expect(execution.terminalInput, 'echo hi\r');
    });
  });
}
