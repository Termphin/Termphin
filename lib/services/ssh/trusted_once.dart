import 'ssh_prompts.dart';

typedef _HostKey = ({String host, int port, String keyType, String key});

/// The host keys accepted for one time only, held in memory for as long as a
/// tab they were accepted for is there and never stored.
///
/// A connection comes back by itself many times while its tab is open, and
/// the short ones beside it - a session list, a rename - go to the same
/// server. Asking again for each would teach the answer yes, so the one given
/// stands for that exact key at that exact address until the tab is closed.
class TrustedOnce {
  final _byTab = <String, Set<_HostKey>>{};
  final _asking = <_HostKey, Future<HostKeyAnswer>>{};

  /// The tab [tab] is gone, and what was accepted for it with it, an answer
  /// still to come included.
  void forget(String tab) => _byTab.remove(tab);

  /// [prompt], answered from here for a key an open tab accepted already.
  /// Two connections asking about the same key at once share one question.
  /// Without a [tab] nothing outlives the connection.
  HostKeyPrompt? answering(HostKeyPrompt? prompt, {String? tab}) {
    if (prompt == null) return null;
    if (tab != null) _byTab.putIfAbsent(tab, () => {});
    return (request) async {
      final key = (
        host: request.host,
        port: request.port,
        keyType: request.keyType,
        key: request.fingerprint,
      );
      final known = _byTab.values.any((keys) => keys.contains(key));
      final answer = known
          ? HostKeyAnswer.once
          : await (_asking[key] ??= _ask(prompt, request, key));
      if (answer == HostKeyAnswer.once) _byTab[tab]?.add(key);
      return answer;
    };
  }

  Future<HostKeyAnswer> _ask(
    HostKeyPrompt prompt,
    HostKeyPromptRequest request,
    _HostKey key,
  ) async {
    try {
      return await prompt(request);
    } finally {
      _asking.removeWhere((asked, _) => asked == key);
    }
  }
}
