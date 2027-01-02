import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'cancel_token.dart';

/// How many packets of a transfer may be on their way at once.
///
/// The terminal shares the connection with the transfer, and a keystroke or
/// its echo waits behind every byte already queued: a window as wide as a fast link needs
/// keeps a slow one a full second behind the keys. So the window follows the
/// link. It grows while answers come back about as fast as they ever did, and
/// shrinks to what the link carries in [tolerated] once they start to queue.
class TransferWindow {
  static const int smallest = 2;
  static const int largest = 64;
  static const int initial = 4;

  /// The queueing an answer may show before the window is too wide.
  static const Duration tolerated = Duration(milliseconds: 100);

  /// How long the fastest answer is believed. A phone that moved from Wi-Fi
  /// to a slower network would otherwise read as queueing for good.
  static const Duration remembered = Duration(seconds: 10);

  int _size = initial;
  Duration? _fastest;
  Duration _measuredFrom = Duration.zero;
  Duration _settledFrom = Duration.zero;

  int get size => _size;

  /// Takes in the answer that came at [now] to a packet sent at [sentAt],
  /// both on the same clock. After the window shrank or started over, packets
  /// sent before that say nothing about it and are left out.
  void answered({required Duration sentAt, required Duration now}) {
    if (now - _measuredFrom >= remembered) {
      _fastest = null;
      _measuredFrom = now;
      _settledFrom = now;
      _size = min(_size, initial);
    }
    if (sentAt < _settledFrom) return;
    final took = now - sentAt;
    final known = _fastest;
    final fastest = known == null || took < known ? took : known;
    _fastest = fastest;
    final allowed = fastest + tolerated;
    if (took <= allowed) {
      _size = min(_size + 1, largest);
    } else {
      final fitting = _size * allowed.inMicroseconds ~/ took.inMicroseconds;
      _size = max(fitting, smallest);
      _settledFrom = now;
    }
  }
}

/// Sends [source] through [write] as packets of [packetSize], several on
/// their way at once as an [TransferWindow] allows, and completes when every
/// one is answered. [onSent] gets the bytes answered so far.
///
/// Encrypting a packet happens on the isolate that draws the screen, so the
/// event loop gets a turn after each one: handed over a megabyte at a time,
/// an upload froze the app for as long as it ran.
///
/// [cancel] also ends the wait for a [source] that gives nothing any more.
Future<void> pipeUpload({
  required Stream<List<int>> source,
  required Future<void> Function(Uint8List data, int offset) write,
  void Function(int sent)? onSent,
  CancelToken? cancel,
  int packetSize = 16 * 1024,
}) async {
  final window = TransferWindow();
  final clock = Stopwatch()..start();
  var offset = 0;
  var answered = 0;
  var waiting = 0;
  (Object, StackTrace)? failure;
  Completer<void>? change;

  void changed() {
    change?.complete();
    change = null;
  }

  unawaited(cancel?.whenCancelled.then((_) => changed()));

  Future<void> until(bool Function() ready) async {
    while (true) {
      cancel?.throwIfCancelled();
      if (failure case (final error, final stackTrace)?) {
        Error.throwWithStackTrace(error, stackTrace);
      }
      if (ready()) return;
      await (change ??= Completer<void>()).future;
    }
  }

  Future<void> send(Uint8List data) async {
    await until(() => waiting < window.size);
    final sentAt = clock.elapsed;
    waiting++;
    unawaited(
      write(data, offset)
          .then((_) {
            window.answered(sentAt: sentAt, now: clock.elapsed);
            answered += data.length;
            onSent?.call(answered);
          })
          .catchError((Object error, StackTrace stackTrace) {
            failure ??= (error, stackTrace);
          })
          .whenComplete(() {
            waiting--;
            changed();
          }),
    );
    offset += data.length;
    await Future<void>.delayed(Duration.zero);
  }

  final gathered = BytesBuilder(copy: false);
  final chunks = StreamIterator(source);
  unawaited(cancel?.whenCancelled.then((_) => chunks.cancel()..ignore()));
  try {
    while (await chunks.moveNext()) {
      cancel?.throwIfCancelled();
      gathered.add(chunks.current);
      if (gathered.length < packetSize) continue;
      final data = gathered.takeBytes();
      var start = 0;
      for (; data.length - start >= packetSize; start += packetSize) {
        await send(Uint8List.sublistView(data, start, start + packetSize));
      }
      if (start < data.length) gathered.add(Uint8List.sublistView(data, start));
    }
  } finally {
    chunks.cancel().ignore();
  }
  cancel?.throwIfCancelled();
  if (gathered.isNotEmpty) await send(gathered.takeBytes());
  await until(() => waiting == 0);
}

/// The first [length] bytes of what [read] reaches, in order, asked for as
/// packets of [packetSize], several at once as a [TransferWindow] allows. A
/// packet that comes back short is where the file ends by now.
Stream<Uint8List> pipeDownload({
  required int length,
  required Future<Uint8List> Function(int offset, int length) read,
  int packetSize = 16 * 1024,
}) {
  final window = TransferWindow();
  final clock = Stopwatch()..start();
  final early = <int, Uint8List>{};
  late final StreamController<Uint8List> output;
  var end = length;
  var asked = 0;
  var given = 0;
  var waiting = 0;
  var over = false;

  void finish() {
    over = true;
    early.clear();
    unawaited(output.close());
  }

  void give() {
    while (!over && !output.isPaused) {
      if (given >= end) return finish();
      final data = early.remove(given);
      if (data == null) return;
      if (data.length < min(packetSize, end - given)) end = given + data.length;
      given += data.length;
      if (data.isNotEmpty) output.add(data);
    }
  }

  void ask() {
    while (!over &&
        !output.isPaused &&
        asked < end &&
        waiting + early.length < window.size) {
      final offset = asked;
      final sentAt = clock.elapsed;
      final size = min(packetSize, end - offset);
      asked += size;
      waiting++;
      Future.sync(() => read(offset, size)).then(
        (data) {
          waiting--;
          window.answered(sentAt: sentAt, now: clock.elapsed);
          if (over) return;
          early[offset] = data;
          give();
          ask();
        },
        onError: (Object error, StackTrace stackTrace) {
          waiting--;
          if (over) return;
          output.addError(error, stackTrace);
          finish();
        },
      );
    }
  }

  void proceed() {
    give();
    ask();
  }

  output = StreamController<Uint8List>(
    onListen: proceed,
    onResume: proceed,
    onCancel: () => over = true,
  );
  return output.stream;
}
