import 'dart:async';
import 'dart:typed_data';

/// [source] with anything longer than [piece] handed on in pieces, the event
/// loop getting a turn after each.
///
/// A socket gives everything the kernel holds in one event, during a download
/// megabytes of it, and dartssh2 decrypts all it is given before it lets go.
/// That runs on the isolate that draws the screen, which stood still
/// meanwhile. What fits in one piece - a keystroke's echo - passes straight
/// through.
Stream<Uint8List> pacedStream(
  Stream<Uint8List> source, {
  int piece = 16 * 1024,
}) {
  late final StreamSubscription<Uint8List> input;
  late final StreamController<Uint8List> output;
  Uint8List? rest;
  Timer? turn;

  void next() {
    turn = null;
    final data = rest;
    if (data == null) return;
    if (data.isEmpty) {
      rest = null;
      input.resume();
      return;
    }
    final end = data.length < piece ? data.length : piece;
    rest = Uint8List.sublistView(data, end);
    turn = Timer(Duration.zero, next);
    output.add(Uint8List.sublistView(data, 0, end));
  }

  output = StreamController<Uint8List>(
    sync: true,
    onListen: () {
      input = source.listen(
        (data) {
          if (data.length <= piece) {
            output.add(data);
            return;
          }
          input.pause();
          rest = data;
          next();
        },
        onError: output.addError,
        onDone: output.close,
      );
    },
    onPause: () {
      turn?.cancel();
      turn = null;
      input.pause();
    },
    onResume: () {
      input.resume();
      if (rest != null) turn ??= Timer(Duration.zero, next);
    },
    onCancel: () {
      turn?.cancel();
      rest = null;
      return input.cancel();
    },
  );
  return output.stream;
}
