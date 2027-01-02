import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/cancel_token.dart';
import 'package:termphin/services/sftp/transfer_pipe.dart';

void main() {
  const packet = 16 * 1024;

  Stream<List<int>> file(int length, {int chunk = 64 * 1024}) async* {
    for (var at = 0; at < length; at += chunk) {
      final size = length - at < chunk ? length - at : chunk;
      yield Uint8List.fromList([
        for (var i = 0; i < size; i++) (at + i) * 7 % 251,
      ]);
    }
  }

  group('pipeUpload', () {
    test('writes every byte where it belongs', () async {
      const length = 3 * 64 * 1024 + 777;
      for (final chunk in [64 * 1024, 10 * 1000, 100]) {
        final written = Uint8List(length);
        final sent = <int>[];
        await pipeUpload(
          source: file(length, chunk: chunk),
          write: (data, offset) async {
            expect(data.length, lessThanOrEqualTo(packet));
            written.setAll(offset, data);
          },
          onSent: sent.add,
        );
        expect(written, [for (var i = 0; i < length; i++) i * 7 % 251]);
        expect(sent.last, length);
      }
    });

    test('lets the rest of the app run between packets', () async {
      var written = 0;
      var most = 0;
      var sinceTurn = 0;
      final turns = Timer.periodic(Duration.zero, (_) => sinceTurn = 0);
      await pipeUpload(
        source: file(4 * 1024 * 1024),
        write: (data, _) async {
          written += data.length;
          sinceTurn += data.length;
          if (sinceTurn > most) most = sinceTurn;
        },
      );
      turns.cancel();

      expect(written, 4 * 1024 * 1024);
      expect(most, lessThanOrEqualTo(4 * packet));
    });

    test('has several packets on their way, never more than allowed', () async {
      var waiting = 0;
      var most = 0;
      await pipeUpload(
        source: file(4 * 1024 * 1024),
        write: (_, _) async {
          waiting++;
          if (waiting > most) most = waiting;
          await Future<void>.delayed(const Duration(milliseconds: 5));
          waiting--;
        },
      );

      expect(most, greaterThan(1));
      expect(most, lessThanOrEqualTo(TransferWindow.largest));
    });

    test('stops when told to while the source gives nothing', () async {
      final cancel = CancelToken();
      final source = StreamController<List<int>>()..add([1, 2, 3]);
      addTearDown(source.close);
      final done = pipeUpload(
        source: source.stream,
        write: (_, _) async {},
        cancel: cancel,
      ).timeout(const Duration(seconds: 2));
      await pumpEventQueue();
      cancel.cancel();

      await expectLater(done, throwsA(isA<TransferCancelled>()));
      expect(source.hasListener, isFalse);
    });

    test('ends on the first packet the server refuses', () async {
      var writes = 0;
      await expectLater(
        pipeUpload(
          source: file(4 * 1024 * 1024),
          write: (_, _) async {
            if (++writes == 3) throw StateError('disk full');
          },
        ),
        throwsStateError,
      );
      expect(writes, lessThan(20));
    });

    test('passes on a source that cannot be read', () async {
      await expectLater(
        pipeUpload(
          source: Stream.error(const FileSystemException('gone')),
          write: (_, _) async {},
        ),
        throwsA(isA<FileSystemException>()),
      );
    });

    test('a cancel gets through while the server says nothing', () async {
      final cancel = CancelToken();
      final upload = pipeUpload(
        source: file(1024 * 1024),
        write: (_, _) => Completer<void>().future,
        cancel: cancel,
      );
      Timer(const Duration(milliseconds: 20), cancel.cancel);

      await expectLater(upload, throwsA(isA<TransferCancelled>()));
    });
  });

  group('pipeDownload', () {
    Uint8List content(int length) =>
        Uint8List.fromList([for (var i = 0; i < length; i++) i * 7 % 251]);

    /// Answers like a server holding [file]: short where it ends, and later
    /// packets often sooner than earlier ones.
    Future<Uint8List> Function(int, int) server(Uint8List file) {
      var asked = 0;
      return (offset, length) async {
        await Future<void>.delayed(Duration(milliseconds: 7 - asked++ % 7));
        final from = offset.clamp(0, file.length);
        return Uint8List.sublistView(
          file,
          from,
          (offset + length).clamp(from, file.length),
        );
      };
    }

    Future<List<int>> collect(Stream<Uint8List> stream) async => [
      for (final part in await stream.toList()) ...part,
    ];

    test('puts packets answered out of order back in order', () async {
      final file = content(40 * packet + 777);
      expect(
        await collect(pipeDownload(length: file.length, read: server(file))),
        file,
      );
    });

    test('ends where a file that shrank ends', () async {
      final file = content(5 * packet + 10);
      expect(
        await collect(pipeDownload(length: 20 * packet, read: server(file))),
        file,
      );
    });

    test('asks for several packets at once, never more than allowed', () async {
      var waiting = 0;
      var most = 0;
      await pipeDownload(
        length: 200 * packet,
        read: (_, length) async {
          waiting++;
          if (waiting > most) most = waiting;
          await Future<void>.delayed(const Duration(milliseconds: 2));
          waiting--;
          return Uint8List(length);
        },
      ).drain<void>();

      expect(most, greaterThan(1));
      expect(most, lessThanOrEqualTo(TransferWindow.largest));
    });

    test('a listener that pauses is not run ahead of', () async {
      var asked = 0;
      final subscription = pipeDownload(
        length: 1000 * packet,
        read: (_, length) async {
          asked++;
          return Uint8List(length);
        },
      ).listen((_) {});
      subscription.pause();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(asked, lessThanOrEqualTo(TransferWindow.largest));
      await subscription.cancel();
    });

    test('ends on the first packet the server refuses', () async {
      var asked = 0;
      await expectLater(
        pipeDownload(
          length: 200 * packet,
          read: (_, length) async {
            if (++asked == 3) throw StateError('gone');
            return Uint8List(length);
          },
        ).drain<void>(),
        throwsStateError,
      );
      expect(asked, lessThan(20));
    });

    test('a cancel does not wait for a silent server', () async {
      final subscription = pipeDownload(
        length: 200 * packet,
        read: (_, _) => Completer<Uint8List>().future,
      ).listen((_) {});
      await subscription.cancel().timeout(const Duration(seconds: 1));
    });
  });

  group('TransferWindow', () {
    /// Runs a window against a link of [rate] bytes a second with [delay]
    /// there and back, and returns the longest a packet took to be answered
    /// once the window had settled, with the share of the link it used.
    ({Duration longest, double used, int size}) run({
      required int rate,
      required Duration delay,
      TransferWindow? window,
      Duration start = Duration.zero,
    }) {
      final w = window ?? TransferWindow();
      final onTheWay = <(Duration, Duration)>[];
      final end = start + const Duration(seconds: 20);
      final each = Duration(microseconds: packet * 1000000 ~/ rate);
      var now = start;
      var free = start;
      var sent = 0;
      var longest = Duration.zero;
      while (now < end) {
        while (onTheWay.length < w.size) {
          free = (free > now ? free : now) + each;
          onTheWay.add((now, free + delay));
          sent += packet;
        }
        final (sentAt, answeredAt) = onTheWay.removeAt(0);
        now = answeredAt;
        w.answered(sentAt: sentAt, now: now);
        if (now - start > const Duration(seconds: 2) &&
            now - sentAt > longest) {
          longest = now - sentAt;
        }
      }
      return (longest: longest, used: sent / (rate * 20), size: w.size);
    }

    test('a slow link keeps a short queue and stays full', () {
      final slow = run(
        rate: 1000 * 1000,
        delay: const Duration(milliseconds: 40),
      );
      expect(slow.longest, lessThan(const Duration(milliseconds: 400)));
      expect(slow.used, greaterThan(0.9));
    });

    test('a fast link far away gets the whole window', () {
      final far = run(
        rate: 50 * 1000 * 1000,
        delay: const Duration(milliseconds: 150),
      );
      expect(far.size, greaterThan(48));
    });

    test('a network that got slower is not mistaken for a queue', () {
      final window = TransferWindow();
      run(
        rate: 20 * 1000 * 1000,
        delay: const Duration(milliseconds: 5),
        window: window,
      );
      final later = run(
        rate: 20 * 1000 * 1000,
        delay: const Duration(milliseconds: 300),
        window: window,
        start: const Duration(seconds: 20),
      );
      expect(later.size, greaterThan(24));
    });
  });
}
