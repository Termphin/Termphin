import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/completion/shell_command.dart';

void main() {
  /// The command being typed at the end of [line]: its words, what the last
  /// one is there for, and what it follows.
  (List<String>, WordRole, String) current(String line) {
    final command = ShellLine.parse(line).current;
    return (
      [for (final word in command.words) word.plain],
      command.role,
      command.after,
    );
  }

  void expectCurrent(
    String line,
    List<String> words,
    WordRole role, [
    String after = '',
  ]) {
    final (gotWords, gotRole, gotAfter) = current(line);
    expect(gotWords, words, reason: line);
    expect(gotRole, role, reason: line);
    expect(gotAfter, after, reason: line);
  }

  test('one command: its name, then its arguments', () {
    expectCurrent('', [''], WordRole.command);
    expectCurrent('gi', ['gi'], WordRole.command);
    expectCurrent('git ', ['git', ''], WordRole.argument);
    expectCurrent('git ch', ['git', 'ch'], WordRole.argument);
    expectCurrent(r'cat My\ D', ['cat', 'My D'], WordRole.argument);
    expectCurrent("cat 'My D", ['cat', 'My D'], WordRole.argument);
    expectCurrent('cat "a b" ', ['cat', 'a b', ''], WordRole.argument);
  });

  test('a pipe, && and ; each begin another command', () {
    expectCurrent('ls | gre', ['gre'], WordRole.command, '|');
    expectCurrent('ls |', [''], WordRole.command, '|');
    expectCurrent('ls | sort -', ['sort', '-'], WordRole.argument, '|');
    expectCurrent('cd a && ls b', ['ls', 'b'], WordRole.argument);
    expectCurrent('make || ec', ['ec'], WordRole.command);
    expectCurrent('a; b; c ', ['c', ''], WordRole.argument);
    expectCurrent('sleep 1 & ki', ['ki'], WordRole.command);
    expectCurrent("echo 'a | b' c", ['echo', 'a | b', 'c'], WordRole.argument);
    expectCurrent(r'echo a\|b', ['echo', 'a|b'], WordRole.argument);
  });

  test('what goes before the name is not the command', () {
    expectCurrent('FOO=1 git ', ['git', ''], WordRole.argument);
    expectCurrent(
      'sudo systemctl re',
      ['systemctl', 're'],
      WordRole.argument,
      'sudo',
    );
    expectCurrent('sudo -u www ls ', ['ls', ''], WordRole.argument, 'sudo');
    expectCurrent('sudo ', [''], WordRole.command, 'sudo');
    expectCurrent('sud', ['sud'], WordRole.command);
    expectCurrent('sudo -', ['sudo', '-'], WordRole.argument);
    expectCurrent('sudo -u ', ['sudo', '-u', ''], WordRole.argument);
    expectCurrent('timeout 5 cu', ['cu'], WordRole.command, 'timeout');
    expectCurrent('if true; then ec', ['ec'], WordRole.command);
    expectCurrent('ls | xargs -n 1 r', ['r'], WordRole.command, 'xargs');
  });

  test('a redirect points to a file and is no argument', () {
    expectCurrent('ls > ', ['ls', ''], WordRole.redirect);
    expectCurrent('ls >> out', ['ls', 'out'], WordRole.redirect);
    expectCurrent('ls 2> er', ['ls', 'er'], WordRole.redirect);
    expectCurrent('ls &> er', ['ls', 'er'], WordRole.redirect);
    expectCurrent('sort < in -', ['sort', '-'], WordRole.argument);
    expectCurrent('make 2>&1 | te', ['te'], WordRole.command, '|');
    expectCurrent('cat << E', ['cat', 'E'], WordRole.free);
  });

  test('a substitution holds a command of its own', () {
    expectCurrent(r'docker rm $(docker ps ', [
      'docker',
      'ps',
      '',
    ], WordRole.argument);
    expectCurrent(r'echo "$(da', ['da'], WordRole.command);
    expectCurrent('echo `da', ['da'], WordRole.command);
    expectCurrent('(cd a; l', ['l'], WordRole.command);
    expectCurrent('diff <(so', ['so'], WordRole.command);

    final closed = ShellLine.parse(r'docker rm $(docker ps -q) we').current;
    expect(
      [for (final w in closed.words) w.raw],
      ['docker', 'rm', r'$(docker ps -q)', 'we'],
    );
    expect(current(r'echo $(ls -l)').$2, WordRole.free);
  });

  test('nothing to guess in a comment or a loop variable', () {
    expectCurrent('for i', ['for', 'i'], WordRole.free);
    expectCurrent('for i in ', ['for', 'i', 'in', ''], WordRole.argument);
    expect(current('ls # no').$2, WordRole.free);
  });

  test('an earlier cd says where the command runs', () {
    expect(ShellLine.parse('cd src && cd a; ls ').directories, ['src', 'a']);
    expect(ShellLine.parse('cd src').directories, isEmpty);
    expect(ShellLine.parse(r'cd $(pwd) && ls ').directories, isEmpty);
  });

  test('every command is listed, for reading history', () {
    final line = ShellLine.parse(r'sudo apt update && echo $(date) | tee log');
    expect(
      [
        for (final c in line.commands) [for (final w in c.words) w.raw],
      ],
      [
        ['apt', 'update'],
        ['date'],
        ['echo', r'$(date)'],
        ['tee', 'log'],
      ],
    );
  });

  test('variables given a value on the line are known', () {
    expect(ShellLine.parse('NAME=x; for f in *; do echo ').assigned, {
      'NAME',
      'f',
    });
  });

  test('the command starts where its name does', () {
    expect(ShellLine.parse('ls | sudo cat a').current.start, 10);
    expect(ShellLine.parse('ls | ').current.start, 5);
  });

  test('in PowerShell a backslash is a character', () {
    final command = ShellLine.parse(r'ls C:\Us | sel', posix: false);
    expect(command.commands.first.words.last.plain, r'C:\Us');
    expect(command.current.words.single.plain, 'sel');
  });

  test('odd lines never throw', () {
    for (final line in [
      r'a\',
      "'",
      '"',
      r'$(',
      ')',
      '`',
      '>',
      '<(',
      '&',
      '|',
      r'"$(a "b',
      'a "b `c" d',
      '((1+',
      r'${',
      '2>',
      '&>',
      '>&',
      '#',
      '\\',
    ]) {
      expect(() => ShellLine.parse(line), returnsNormally, reason: line);
      expect(
        () => ShellLine.parse(line, posix: false),
        returnsNormally,
        reason: line,
      );
    }
  });

  test('a variable being typed', () {
    expect(variableBeingTyped(r'$HO')?.name, 'HO');
    expect(variableBeingTyped(r'"a/${HO')?.braced, isTrue);
    expect(variableBeingTyped(r"'$HO"), isNull);
    expect(variableBeingTyped(r'\$HO'), isNull);
    expect(variableBeingTyped(r'$HOME/'), isNull);
    expect(variableBeingTyped(r'$'), isNull);
  });
}
