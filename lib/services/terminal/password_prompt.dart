/// The words a program asks for a secret with, in the languages a server's
/// `sudo`, `su`, `ssh` or `passwd` commonly answers in.
const _secretWords = [
  'password',
  'passphrase',
  'passcode',
  'passwort',
  'kennwort',
  'mot de passe',
  'contraseña',
  'senha',
  'hasło',
  'пароль',
];

final _promptEnd = RegExp(r'[:：]\s*$');

/// Whether [beforeCursor] - the cursor's row up to the cursor - is a program
/// waiting for a password: `[sudo] password for deploy:`, `Password:`,
/// `Enter passphrase for key '/home/me/.ssh/id_ed25519':`.
///
/// Read off the text alone, since a terminal cannot tell that echo is off.
/// So the row has to end in a colon right where the cursor waits, and the
/// secret word has to be in the last stretch of it: a log line that merely
/// mentions a password, or a shell prompt the user has typed past, does not
/// count.
bool isPasswordPrompt(String beforeCursor) {
  if (!_promptEnd.hasMatch(beforeCursor)) return false;
  final text = beforeCursor.trimRight().toLowerCase();
  final tail = text.length > 80 ? text.substring(text.length - 80) : text;
  return _secretWords.any(tail.contains);
}
