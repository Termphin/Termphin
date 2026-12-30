import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/services/ssh/ssh_prompts.dart';
import 'package:termphin/services/ssh/typed_passwords.dart';

import '../../support/fixtures.dart';

void main() {
  final web = profileFixture(id: 'web');
  final bastion = profileFixture(id: 'bastion');
  late TypedPasswords typed;
  late List<String> answers;
  late List<String> asked;

  setUp(() {
    typed = TypedPasswords();
    answers = [];
    asked = [];
  });

  Future<String?> ask(
    String prompt, {
    bool byApp = false,
    bool echo = false,
    SshProfile? machine,
  }) async {
    final given =
        await typed.answering((request) async {
          asked.add(request.questions.single.prompt);
          return [answers.removeAt(0)];
        })!(
          KeyboardInteractiveRequest(
            name: '',
            instruction: '',
            questions: [
              KeyboardInteractiveQuestion(prompt: prompt, echo: echo),
            ],
            byApp: byApp,
          ).from(machine ?? web),
        );
    return given?.single;
  }

  test('a server asking for the password just typed gets it', () async {
    answers = ['secret', '123456'];
    typed.begin();
    expect(await ask('Password for me@web', byApp: true), 'secret');
    expect(await ask('(me@web) Password: '), 'secret');
    expect(await ask('Verification code: '), '123456');
    expect(asked, ['Password for me@web', 'Verification code: ']);
  });

  test('a reconnect does not ask for it again', () async {
    answers = ['secret'];
    typed.begin();
    await ask('Password:');
    typed.begin();
    expect(await ask('Password:'), 'secret');
    expect(asked, hasLength(1));
  });

  test('one refused is asked for again', () async {
    answers = ['wrong', 'right'];
    typed.begin();
    await ask('Password:');
    typed.begin();
    expect(await ask('Password:'), 'wrong');
    expect(await ask('Password:'), 'right');
    typed.begin();
    expect(await ask('Password:'), 'right');

    typed.forget();
    answers = ['new'];
    expect(await ask('Password:'), 'new');
  });

  test('a jump host never gets the password of the machine behind', () async {
    answers = ['secret', 'other'];
    typed.begin();
    await ask('Password:');
    expect(await ask('Password:', machine: bastion), 'other');
  });

  test('other hidden questions are always the person\'s', () async {
    answers = ['secret', 'a', 'b', 'c'];
    typed.begin();
    await ask('Password:');
    typed.begin();
    expect(await ask('New password:'), 'a');
    expect(await ask('One-time password (OATH) for me:'), 'b');
    expect(await ask('Password:', echo: true), 'c');
  });
}
