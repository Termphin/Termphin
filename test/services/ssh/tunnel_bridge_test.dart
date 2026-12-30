import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/ssh/tunnel_bridge.dart';

class _Channel implements SSHSocket {
  final incoming = StreamController<Uint8List>();
  late final StreamController<List<int>> outgoing = StreamController(
    onCancel: () => unawaited(outgoing.close()),
  );
  final _done = Completer<void>();
  bool destroyed = false;

  @override
  Stream<Uint8List> get stream => incoming.stream;

  @override
  StreamSink<List<int>> get sink => outgoing.sink;

  @override
  Future<void> get done => _done.future;

  @override
  Future<void> close() async => destroy();

  @override
  void destroy() {
    destroyed = true;
    if (!_done.isCompleted) _done.complete();
    if (!incoming.isClosed) unawaited(incoming.close());
  }

  @override
  Future<void> flush() async {}
}

/// Closes with a reset instead of a goodbye: linger on, for zero seconds.
void _reset(Socket socket) {
  final linger = ByteData(8)
    ..setInt32(0, 1, Endian.host)
    ..setInt32(4, 0, Endian.host);
  socket.setRawOption(
    RawSocketOption(
      RawSocketOption.levelSocket,
      13,
      linger.buffer.asUint8List(),
    ),
  );
  socket.destroy();
}

void main() {
  Future<(Socket program, _Channel channel, Future<void> bridge)> open() async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    final program = await Socket.connect(server.address, server.port);
    addTearDown(program.destroy);
    final channel = _Channel();
    return (program, channel, bridgeTunnel(await server.first, channel));
  }

  test(
    'carries bytes both ways and ends when both sides are through',
    () async {
      final (program, channel, bridge) = await open();
      final sent = channel.outgoing.stream.expand((b) => b).toList();
      final received = program.expand((b) => b).toList();
      program.add([1, 2, 3]);
      await program.close();
      channel.incoming.add(Uint8List.fromList([4, 5]));
      await channel.incoming.close();
      expect(await sent, [1, 2, 3]);
      expect(await received, [4, 5]);
      await bridge;
    },
  );

  test('a program that resets ends its channel and nothing else', () async {
    final uncaught = <Object>[];
    await runZonedGuarded(() async {
      final (program, channel, bridge) = await open();
      channel.outgoing.stream.listen((_) {});
      channel.incoming.add(Uint8List(1024));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      _reset(program);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      for (var i = 0; i < 5 && !channel.incoming.isClosed; i++) {
        channel.incoming.add(Uint8List(1024));
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await bridge.timeout(const Duration(seconds: 5));
      expect(channel.destroyed, isTrue);
    }, (error, _) => uncaught.add(error));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(uncaught, isEmpty);
  }, skip: Platform.isLinux ? false : 'the reset is asked for the Linux way');
}
