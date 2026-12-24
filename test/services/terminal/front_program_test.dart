import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/terminal/front_program.dart';

FrontProgram _named(String name) => (name: name, reports: false);

void main() {
  test('reads the marker, empty for the shell, and nothing else', () {
    expect(frontProgramFrom('5387;termphin-program;claude'), _named('claude'));
    expect(frontProgramFrom('5387;termphin-program;'), _named(''));
    expect(frontProgramFrom('5387;termphin-program;claude-code;agent'), (
      name: 'claude-code',
      reports: true,
    ));
    expect(frontProgramFrom('5384;termphin-master;0.26.1'), isNull);
  });

  test('knows an agent by its first word, whatever it was asked to do', () {
    expect(isAgentInFront(null), isFalse);
    for (final agent in ['claude', 'codex resume', 'goose', 'cursor-agent']) {
      expect(isAgentInFront(_named(agent)), isTrue, reason: agent);
    }
    for (final other in ['', 'vim', 'ssh', 'claudette']) {
      expect(isAgentInFront(_named(other)), isFalse, reason: other);
    }
  });

  test('knows an agent nobody listed by its own word', () {
    const program = (name: 'brand-new', reports: true);
    expect(isAgentInFront(program), isTrue);
    expect(takesNoCommands(program), isTrue);
  });

  test('only what is known to read no commands counts as such', () {
    expect(takesNoCommands(null), isFalse);
    expect(takesNoCommands(_named('claude')), isTrue);
    expect(takesNoCommands(_named('python3')), isTrue);
    for (final shell in ['', 'bash', 'ssh', 'docker exec', 'nix']) {
      expect(takesNoCommands(_named(shell)), isFalse, reason: shell);
    }
  });
}
