import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/known_host.dart';
import 'package:termphin/services/ssh/ssh_prompts.dart';
import 'package:termphin/services/ssh/trusted_once.dart';

HostKeyPromptRequest _key({
  String host = 'example.com',
  int port = 22,
  String fingerprint = 'SHA256:aaa',
}) => HostKeyPromptRequest(
  host: host,
  port: port,
  keyType: 'ssh-ed25519',
  fingerprint: fingerprint,
  verdict: HostKeyVerdict.unknown,
);

void main() {
  late TrustedOnce trusted;
  late int asked;
  late HostKeyAnswer answer;

  Future<HostKeyAnswer> prompt(HostKeyPromptRequest request) async {
    asked++;
    return answer;
  }

  setUp(() {
    trusted = TrustedOnce();
    asked = 0;
    answer = HostKeyAnswer.once;
  });

  test('stands for that key at that address and no other', () async {
    final ask = trusted.answering(prompt, tab: 'a')!;
    await ask(_key());
    expect(await ask(_key()), HostKeyAnswer.once);
    expect(asked, 1);

    await ask(_key(fingerprint: 'SHA256:other'));
    await ask(_key(host: 'other.example.com'));
    await ask(_key(port: 2222));
    expect(asked, 4);
  });

  test('a refusal is not remembered', () async {
    answer = HostKeyAnswer.refuse;
    final ask = trusted.answering(prompt, tab: 'a')!;
    await ask(_key());
    await ask(_key());
    expect(asked, 2);
  });

  test('lasts while any tab it was used for is open', () async {
    await trusted.answering(prompt, tab: 'a')!(_key());
    await trusted.answering(prompt, tab: 'b')!(_key());
    trusted.forget('a');
    await trusted.answering(prompt, tab: 'b')!(_key());
    expect(asked, 1);

    trusted.forget('b');
    await trusted.answering(prompt, tab: 'b')!(_key());
    expect(asked, 2);
  });

  test('two connections at once share one question', () async {
    final open = Completer<HostKeyAnswer>();
    Future<HostKeyAnswer> slow(HostKeyPromptRequest request) {
      asked++;
      return open.future;
    }

    final both = [
      trusted.answering(slow, tab: 'a')!(_key()),
      trusted.answering(slow, tab: 'b')!(_key()),
    ];
    open.complete(HostKeyAnswer.once);
    expect(await Future.wait(both), [HostKeyAnswer.once, HostKeyAnswer.once]);
    expect(asked, 1);
  });

  test('an answer to a tab closed meanwhile is not kept', () async {
    final open = Completer<HostKeyAnswer>();
    final late = trusted.answering((_) => open.future, tab: 'a')!(_key());
    trusted.forget('a');
    open.complete(HostKeyAnswer.once);
    await late;

    await trusted.answering(prompt)!(_key());
    expect(asked, 1);
  });

  test('with nobody to ask there is no answer', () {
    expect(trusted.answering(null, tab: 'a'), isNull);
  });
}
