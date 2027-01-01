import 'ssh_prompts.dart';

/// The login passwords typed for one session, held in memory for as long as
/// its tab is there and never stored.
///
/// A machine without a saved password would otherwise ask again on every
/// reconnect, and one that wants the password through its own questions - as
/// servers with a second factor do - twice in the same sign-in: once asked by
/// the app, once by the server.
class TypedPasswords {
  final _byMachine = <String, String>{};

  /// Who was answered from here since [begin]: the machine, and whether its
  /// server or the app was asking. A question asked again means the answer
  /// was refused, so the person is asked instead.
  final _answered = <(String, bool)>{};

  /// A new sign-in starts.
  void begin() => _answered.clear();

  /// The server refused the sign-in, so what was typed is not worth keeping.
  void forget() {
    _byMachine.clear();
    _answered.clear();
  }

  /// Takes in what was typed for [other], whose connection is shared and may
  /// close first.
  void learnFrom(TypedPasswords other) => _byMachine.addAll(other._byMachine);

  /// [prompt], answered from here where the question is a login password that
  /// was typed already.
  KeyboardInteractivePrompt? answering(KeyboardInteractivePrompt? prompt) {
    if (prompt == null) return null;
    return (request) async {
      final machine = request.machine?.id;
      if (machine == null || !_asksForPassword(request)) {
        return prompt(request);
      }
      final first = _answered.add((machine, request.byApp));
      final known = _byMachine[machine];
      if (known != null && first) return [known];
      _byMachine.remove(machine);
      final answers = await prompt(request);
      final typed = answers?.firstOrNull;
      if (typed != null && typed.isNotEmpty) _byMachine[machine] = typed;
      return answers;
    };
  }

  /// Whether [request] is for the login password and nothing else. A server's
  /// question counts only when it is the plain one PAM asks - `Password:`,
  /// with whose at most - and not a new or a one-time password.
  static bool _asksForPassword(KeyboardInteractiveRequest request) {
    if (request.byApp) return true;
    if (request.questions.length != 1) return false;
    final question = request.questions.single;
    return !question.echo && _loginPassword.hasMatch(question.prompt.trim());
  }

  static final _loginPassword = RegExp(
    r"^(\([^)]*\)\s*)?(\S+'s )?password( for \S+)?\s*:?$",
    caseSensitive: false,
  );
}
