import 'dart:async';

/// Thrown when a transfer is stopped by the user. The message doubles as the
/// translation key the rest of the SFTP layer speaks in, so `resolveSftpError`
/// keeps working without knowing this type exists.
class TransferCancelled implements Exception {
  const TransferCancelled();

  @override
  String toString() => 'Exception: sftp.errors.cancelled';
}

/// Thrown when the system ended a transfer after the app was left. Unlike
/// [TransferCancelled] it is a failure: the user may not have asked for it,
/// so it has to say what happened. It reads as a translation key the same way.
class TransferInterrupted implements Exception {
  const TransferInterrupted();

  @override
  String toString() => 'Exception: sftp.errors.interrupted';
}

/// Cancellation for one transfer.
///
/// [isCancelled] is what a loop polls between chunks; [whenCancelled] is what
/// lets a *stalled* read give up the moment the user asks, instead of waiting
/// for a next chunk that may never arrive.
class CancelToken {
  final Completer<void> _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;

  Future<void> get whenCancelled => _cancelled.future;

  /// Whether the system stopped the transfer rather than the user.
  bool get isInterrupted => _interrupted;
  bool _interrupted = false;

  /// What a stopped transfer fails with.
  Exception get reason =>
      _interrupted ? const TransferInterrupted() : const TransferCancelled();

  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  /// Stops the transfer like [cancel], but as something that went wrong.
  void interrupt() {
    if (_cancelled.isCompleted) return;
    _interrupted = true;
    _cancelled.complete();
  }

  void throwIfCancelled() {
    if (isCancelled) throw reason;
  }

  /// Fails [operation] as soon as the token trips, for awaits that have no
  /// cancellation of their own. The operation itself keeps running; the caller
  /// is expected to tear down whatever it was writing to.
  Future<T> race<T>(Future<T> operation) {
    if (isCancelled) throw reason;
    return Future.any([operation, whenCancelled.then<T>((_) => throw reason)]);
  }
}
