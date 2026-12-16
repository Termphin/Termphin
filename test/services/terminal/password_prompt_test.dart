import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/terminal/password_prompt.dart';

void main() {
  test('reads the prompts programs ask for a password with', () {
    for (final prompt in [
      '[sudo] password for deploy: ',
      'Password:',
      'Password: ',
      "Enter passphrase for key '/home/me/.ssh/id_ed25519': ",
      'deploy@db-1\'s password: ',
      'Mot de passe : ',
      '[sudo] hasło użytkownika deploy: ',
      'Passwort: ',
      'Enter PEM pass phrase passcode:',
    ]) {
      expect(isPasswordPrompt(prompt), isTrue, reason: prompt);
    }
  });

  test('does not take other rows for one', () {
    for (final row in [
      'deploy@web-1:~\$ ',
      'deploy@web-1:~\$ grep password config.yml',
      'password changed for deploy',
      'Username: ',
      'Continue? [y/N]: ',
      'password reset link sent to you: see mail',
      '',
    ]) {
      expect(isPasswordPrompt(row), isFalse, reason: row);
    }
  });

  test('the secret word has to be near the end of a long row', () {
    final long = 'password ${'x' * 120} enter your username:';
    expect(isPasswordPrompt(long), isFalse);
  });
}
