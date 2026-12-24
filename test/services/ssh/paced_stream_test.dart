import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/ssh/paced_stream.dart';

void main() {
  const piece = 16 * 1024;
  Uint8List bytes(int length) =>
      Uint8List.fromList([for (var i = 0; i < length; i++) i * 7 % 251]);

  test('a big event arrives whole, in order, with turns in between', () async {
    final data = bytes(1024 * 1024 + 5);
    final got = BytesBuilder();
    var sinceTurn = 0;
    var most = 0;
    final turns = Timer.periodic(Duration.zero, (_) => sinceTurn = 0);
    await for (final part in pacedStream(Stream.fromIterable([data, data]))) {
      got.add(part);
      sinceTurn += part.length;
      if (sinceTurn > most) most = sinceTurn;
    }
    turns.cancel();

    expect(got.takeBytes(), [...data, ...data]);
    expect(most, lessThanOrEqualTo(4 * piece));
  });

  test('a small event passes at once', () {
    final source = StreamController<Uint8List>(sync: true);
    addTearDown(source.close);
    final got = <Uint8List>[];
    pacedStream(source.stream).listen(got.add);
    source.add(bytes(80));

    expect(got.single, bytes(80));
  });

  test('a pause holds the rest back until the listener goes on', () async {
    final got = <int>[];
    late final StreamSubscription<Uint8List> subscription;
    addTearDown(() => subscription.cancel());
    final done = Completer<void>();
    subscription = pacedStream(Stream.value(bytes(3 * piece))).listen((part) {
      got.add(part.length);
      if (got.length == 1) subscription.pause();
    }, onDone: done.complete);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(got, [piece]);

    subscription.resume();
    await done.future;
    expect(got, [piece, piece, piece]);
  });

  test('nothing comes after a cancel, and the source is let go', () async {
    var cancelled = false;
    final source = StreamController<Uint8List>(
      onCancel: () => cancelled = true,
    );
    addTearDown(source.close);
    final got = <int>[];
    final subscription = pacedStream(
      source.stream,
    ).listen((part) => got.add(part.length));
    source.add(bytes(4 * piece));
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel();
    final before = got.length;
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(got.length, before);
    expect(cancelled, isTrue);
  });

  test('a reset connection still reads as an error', () {
    expect(
      pacedStream(Stream.error(const SocketException('reset'))),
      emitsInOrder([emitsError(isA<SocketException>()), emitsDone]),
    );
  });
}
