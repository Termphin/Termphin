import 'dart:async';

import 'cancel_token.dart';

/// The largest file that shares the connection with others. A small one costs
/// mostly the round trips to open and close it, which several can wait out
/// together; a large one fills the link by itself.
const kSmallFileLimit = 256 * 1024;

/// How many of them go together.
const kSmallFilesAtOnce = 16;

/// Runs [work] over [items], started in order: [isSmall] ones several at a
/// time, any other by itself.
///
/// The first failure, or [cancel], starts nothing more. What is already
/// running is waited for, so nothing still writes once this ends.
Future<void> runPooled<T>(
  Iterable<T> items, {
  required bool Function(T item) isSmall,
  required Future<void> Function(T item) work,
  CancelToken? cancel,
}) async {
  final running = <Future<void>>{};
  (Object, StackTrace)? failure;

  Future<void> room(int atMost) async {
    while (running.length > atMost) {
      await Future.any(running);
    }
  }

  void start(T item) {
    late final Future<void> task;
    task = work(item)
        .catchError((Object error, StackTrace stack) {
          failure ??= (error, stack);
        })
        .whenComplete(() => running.remove(task));
    running.add(task);
  }

  for (final item in items) {
    final small = isSmall(item);
    await room(small ? kSmallFilesAtOnce - 1 : 0);
    if (failure != null || (cancel?.isCancelled ?? false)) break;
    start(item);
    if (!small) await room(0);
  }
  await room(0);
  if (failure case (final error, final stack)?) {
    Error.throwWithStackTrace(error, stack);
  }
  cancel?.throwIfCancelled();
}
