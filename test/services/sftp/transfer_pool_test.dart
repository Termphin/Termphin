import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/cancel_token.dart';
import 'package:termphin/services/sftp/transfer_pool.dart';

void main() {
  late List<int> started;
  late Map<int, Completer<void>> gates;

  setUp(() {
    started = [];
    gates = {};
  });

  /// Small ones are the numbers under 100.
  Future<void> run(List<int> items, {CancelToken? cancel}) => runPooled(
    items,
    cancel: cancel,
    isSmall: (item) => item < 100,
    work: (item) {
      started.add(item);
      return (gates[item] = Completer<void>()).future;
    },
  );

  test('small ones run together, up to a few', () async {
    const first = kSmallFilesAtOnce;
    final done = run([for (var i = 0; i < first + 3; i++) i]);
    await pumpEventQueue();
    expect(started, [for (var i = 0; i < first; i++) i]);

    gates[3]!.complete();
    await pumpEventQueue();
    expect(started, [for (var i = 0; i <= first; i++) i]);

    while (gates.values.any((gate) => !gate.isCompleted)) {
      for (final gate in [...gates.values]) {
        if (!gate.isCompleted) gate.complete();
      }
      await pumpEventQueue();
    }
    await done;
    expect(started, hasLength(first + 3));
  });

  test('a large one has the connection to itself', () async {
    final done = run([1, 2, 100, 3]);
    await pumpEventQueue();
    expect(started, [1, 2]);

    gates[1]!.complete();
    await pumpEventQueue();
    expect(started, [1, 2], reason: 'one small one is still going');

    gates[2]!.complete();
    await pumpEventQueue();
    expect(started, [1, 2, 100]);

    gates[100]!.complete();
    await pumpEventQueue();
    expect(started, [1, 2, 100, 3]);
    gates[3]!.complete();
    await done;
  });

  test('a failure starts nothing more and waits for what runs', () async {
    Object? failure;
    unawaited(
      run([
        for (var i = 0; i < kSmallFilesAtOnce + 3; i++) i,
      ]).catchError((Object error) => failure = error),
    );
    await pumpEventQueue();
    gates[0]!.completeError('first');
    gates[1]!.completeError('second');
    await pumpEventQueue();
    expect(started, hasLength(kSmallFilesAtOnce));
    expect(failure, isNull);

    for (var i = 2; i < kSmallFilesAtOnce; i++) {
      gates[i]!.complete();
    }
    await pumpEventQueue();
    expect(failure, 'first');
    expect(started, hasLength(kSmallFilesAtOnce));
  });

  test('cancelling starts nothing more', () async {
    final cancel = CancelToken();
    final done = run([100, 101], cancel: cancel);
    await pumpEventQueue();
    cancel.cancel();
    gates[100]!.complete();
    await expectLater(done, throwsA(isA<TransferCancelled>()));
    expect(started, [100]);
  });
}
