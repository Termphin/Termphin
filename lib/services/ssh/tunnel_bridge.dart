import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';

/// Carries bytes both ways between a program's [socket] and the [channel] a
/// tunnel opened for it, until both ends are through.
///
/// Never throws, and no error of the socket gets into the channel. A program
/// may hang up with a reset - a closed browser tab, a cancelled request - and
/// that is the end of its own connection only. Passed on, the error surfaces
/// inside the SSH client, in the zone the whole connection lives in, which
/// takes it for a dead link.
Future<void> bridgeTunnel(Socket socket, SSHSocket channel) async {
  void hangUp(Object _) {
    socket.destroy();
    channel.destroy();
  }

  unawaited(socket.done.then<void>((_) {}, onError: hangUp));
  unawaited(channel.done.then<void>((_) {}, onError: hangUp));
  final sending = socket
      .cast<List<int>>()
      .handleError(hangUp)
      .pipe(channel.sink)
      .then<void>((_) {}, onError: hangUp);
  final receiving = channel.stream
      .cast<List<int>>()
      .handleError(hangUp)
      .pipe(socket)
      .then<void>((_) {}, onError: hangUp);
  await sending;
  await receiving;
}
