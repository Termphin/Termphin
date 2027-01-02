import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';

import '../../utils/sftp_path.dart';
import 'cancel_token.dart';
import 'disk_usage.dart';
import 'file_permissions.dart';
import 'local_names.dart';
import 'remote_file_commands.dart';
import 'sftp_remote_ops.dart';
import 'transfer_pipe.dart';

/// One entry found while walking a remote directory tree.
class SftpWalkEntry {
  const SftpWalkEntry({
    required this.remotePath,
    required this.relativePath,
    required this.isDirectory,
    this.size,
    this.permissions,
  });

  final String remotePath;

  /// Path relative to the directory the walk started at, using `/`.
  final String relativePath;
  final bool isDirectory;
  final int? size;

  /// The nine permission bits, of what it leads to for a link. Null where the
  /// server does not say.
  final int? permissions;
}

/// The nine permission bits of [attrs].
int? permissionsOf(SftpFileAttrs attrs) => switch (attrs.mode) {
  final mode? => mode.value & FilePermissions.all,
  null => null,
};

/// How much to read from a file the server reports no size for. `read()` with
/// no length asks for the size and stops at 0, so `/proc`, `/sys` and similar
/// virtual files - which report 0 but have contents - would otherwise download
/// as empty. Reading with an explicit length stops at EOF anyway, so this is
/// only the ceiling for a file that never ends, like a device node.
const _unknownSizeReadCap = 8 * 1024 * 1024;

/// How long a local flush or close may take before the write counts as failed.
/// Both hang outright on a sink that has already errored.
const _localWriteTimeout = Duration(seconds: 5);

/// A command the server ran and refused, carrying what it said. Its
/// `toString` is that message, so it reaches the user as written.
class RemoteCommandException implements Exception {
  const RemoteCommandException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Why something could not be done as root.
enum RootRefusal {
  /// sudo wants a password and none was given.
  needsPassword,

  /// The password was not the right one.
  wrongPassword,
}

class RootRefused implements Exception {
  const RootRefused(this.reason);

  final RootRefusal reason;
}

/// An entry found by [SftpService.search]: the entry as a listing would have
/// it, named by its path relative to where the search started.
typedef SftpMatches = ({List<SftpName> entries, bool more});

class SftpService {
  final Future<SSHClient> Function() _client;
  final Future<SftpClient> Function(SSHClient client) _openSftp;
  SftpClient? _sftp;

  /// The connection [_sftp] was opened on.
  SSHClient? _sftpOwner;

  /// Temporary files a lost connection kept from being removed. Shared by the
  /// services of a session, so whichever connects next cleans up.
  final Set<String> _unfinished;

  SftpService(SSHClient client) : this.resolving(() async => client);

  /// Asks [client] for the connection before every operation, so a service
  /// that outlives a reconnect - an open file browser - moves onto the new
  /// connection instead of failing on the dead one for good.
  SftpService.resolving(
    Future<SSHClient> Function() client, {
    Set<String>? unfinished,
  }) : _client = client,
       _unfinished = unfinished ?? {},
       _openSftp = ((client) => client.sftp());

  @visibleForTesting
  SftpService.test(SSHClient client, Future<SftpClient> Function() openSftp)
    : _client = (() async => client),
      _unfinished = {},
      _openSftp = ((_) => openSftp());

  Future<void>? _opening;

  /// Opens the SFTP channel, if there is none on the connection there is now.
  /// Several operations may ask at once; they share the one opened.
  Future<void> init() =>
      _opening ??= _open().whenComplete(() => _opening = null);

  Future<void> _open() async {
    final SSHClient client;
    try {
      client = await _client();
    } catch (_) {
      throw Exception('sftp.errors.connectionLost');
    }
    if (_sftp != null && identical(_sftpOwner, client)) return;
    if (_sftp != null) _invalidate();
    try {
      _sftp = await _openSftp(client);
      _sftpOwner = client;
    } on SSHChannelOpenError {
      throw Exception('sftp.errors.connectionLost');
    } on SocketException {
      throw Exception('sftp.errors.networkError');
    } on TimeoutException {
      throw Exception('sftp.errors.timeout');
    } catch (error) {
      throw _mapError(error);
    }
    await _removeUnfinished();
  }

  Future<void> _removeUnfinished() async {
    for (final path in [..._unfinished]) {
      _unfinished.remove(path);
      await _removeTemporary(path);
    }
  }

  /// Removes the temporary file at [path], or remembers it for the next
  /// connection when this one is gone.
  Future<void> _removeTemporary(String path) async {
    try {
      await sftp.remove(path);
    } on SftpStatusError {
      return;
    } catch (_) {
      _unfinished.add(path);
    }
  }

  /// Closes the SFTP channel. Each [SftpService] opens its own, and sshd caps
  /// channels per connection (MaxSessions, 10 by default) - one left open per
  /// upload or browser visit starves the connection until every new one is
  /// refused. A later call opens a fresh channel.
  Future<void> close() async {
    try {
      await _opening;
    } catch (_) {}
    final open = _sftp;
    _sftp = null;
    try {
      await open?.close();
    } catch (_) {}
  }

  /// Drops the cached SFTP session so the next operation reopens it. Called
  /// when an operation reveals the underlying channel is dead (e.g. after an
  /// SSH reconnect), since [_sftp] otherwise stays a live-looking but
  /// unusable handle forever.
  void _invalidate() {
    _sftp = null;
    _sftpOwner = null;
  }

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      await init();
      return await body();
    } catch (error) {
      final mapped = _mapError(error);
      if (_isConnectionError(error)) _invalidate();
      throw mapped;
    }
  }

  bool _isConnectionError(Object error) {
    if (error is SftpAbortError) return true;
    if (error is SSHSocketError || error is SSHChannelOpenError) return true;
    if (error is SSHStateError) return true;
    if (error is SocketException) return true;
    if (error is SftpStatusError) {
      return error.code == SftpStatusCode.connectionLost ||
          error.code == SftpStatusCode.noConnection;
    }
    return false;
  }

  SftpClient get sftp {
    if (_sftp == null) throw Exception('sftp.errors.connectionLost');
    return _sftp!;
  }

  Future<List<SftpName>> listDirectory(String path) {
    return _guard(() => sftp.listdir(path));
  }

  Future<SftpFileAttrs> stat(String path, {bool followLink = true}) {
    return _guard(() => sftp.stat(path, followLink: followLink));
  }

  Future<void> createDirectory(String path) {
    return _guard(() => sftp.mkdir(path));
  }

  Future<void> createEmptyFile(String path) {
    return _guard(() async {
      final file = await sftp.open(
        path,
        mode:
            SftpFileOpenMode.create |
            SftpFileOpenMode.write |
            SftpFileOpenMode.exclusive,
      );
      await file.close();
    });
  }

  /// Whether something is at [path]. Only a "no such file" counts as absent:
  /// a stat this account may not perform says nothing about what is there, and
  /// the one caller uses this to decide whether to ask before overwriting -
  /// where guessing "nothing there" is the answer that loses a file.
  Future<bool> exists(String path) async {
    try {
      await stat(path, followLink: false);
      return true;
    } catch (error) {
      return !error.toString().contains('sftp.errors.notFound');
    }
  }

  /// Streams [remotePath] into [localPath], reporting bytes rather than a
  /// fraction so the caller can show sizes and a transfer rate. [onProgress]
  /// gets a null total when the server did not say how big the file is.
  ///
  /// A cancelled transfer stops at once - mid-chunk, even on a link that has
  /// gone quiet - and leaves no partial file behind.
  ///
  /// Chunks go through a [StreamController] and `addStream` rather than
  /// straight into [IOSink.add]: a sink whose open or write failed (a full
  /// disk, an ejected card, a revoked SAF grant) reports that on the future
  /// `addStream` returns, while `add` routes it to the top-level zone as an
  /// uncaught crash and leaves `flush`/`close` hanging for good. That same
  /// write failure is passed to [_drain] as `failure`, so a failed sink stops
  /// the drain reading more of the remote file into the (now stuck) buffer.
  /// Progress is throttled to about 12 reports a second, since a fast link
  /// delivers chunks far quicker than a frame renders. The buffer's own close
  /// is not awaited - once `addStream` has failed its subscription is gone,
  /// and closing a controller nothing is listening to never completes;
  /// awaiting `pump` afterwards is what actually surfaces whether the write
  /// finished. A sink close is bounded too, since a close on an already-failed
  /// sink hangs the same way a write does. [FileSystemException] is not
  /// always mapped to a generic write error: a full disk has its own, more
  /// useful message.
  ///
  /// With [resumable], what arrived before a failure stays in [localPath] and
  /// the next call goes on from there. Whether the file on the server is
  /// still the same one is for the caller to know.
  Future<void> downloadFile(
    String remotePath,
    String localPath, {
    void Function(int received, int? total)? onProgress,
    CancelToken? cancel,
    bool resumable = false,
  }) async {
    await _guard(() async {
      cancel?.throwIfCancelled();
      final asked = sftp.stat(remotePath)..ignore();
      final file = await sftp.open(remotePath);
      IOSink? sink;
      var completed = false;
      try {
        final fileStat = await asked;
        final totalSize = (fileStat.size ?? 0) > 0 ? fileStat.size : null;

        final present = resumable && totalSize != null
            ? await _lengthOf(localPath)
            : 0;
        final start = present <= (totalSize ?? 0) ? present : 0;
        sink = File(
          localPath,
        ).openWrite(mode: start > 0 ? FileMode.append : FileMode.write);
        final buffer = StreamController<Uint8List>();
        final pump = sink.addStream(buffer.stream);
        final writeFailure = Completer<Object>();
        unawaited(
          pump.then(
            (_) {},
            onError: (Object error) {
              if (!writeFailure.isCompleted) writeFailure.complete(error);
            },
          ),
        );

        var received = start;
        var lastReported = DateTime.fromMillisecondsSinceEpoch(0);
        try {
          await _drain(
            totalSize == null
                ? file.read(length: _unknownSizeReadCap)
                : pipeDownload(
                    length: totalSize - start,
                    read: (offset, length) =>
                        file.readBytes(offset: start + offset, length: length),
                  ),
            cancel: cancel,
            failure: writeFailure.future,
            onChunk: (chunk) {
              buffer.add(chunk);
              received += chunk.length;
              final now = DateTime.now();
              if (now.difference(lastReported) >=
                  const Duration(milliseconds: 80)) {
                lastReported = now;
                onProgress?.call(received, totalSize);
              }
            },
          );
        } finally {
          unawaited(buffer.close().catchError((_) {}));
        }
        await pump;
        onProgress?.call(received, totalSize ?? received);
        await _bounded(sink.flush());
        completed = true;
      } on FileSystemException catch (error) {
        throw _mapError(error);
      } finally {
        try {
          final closing = sink?.close();
          if (closing != null) await _bounded(closing);
        } catch (_) {
        } finally {
          file.close().ignore();
        }
        final stopped = cancel?.isCancelled ?? false;
        final keep = resumable && !(stopped && !cancel!.isInterrupted);
        if (!completed && !keep) await _deleteQuietly(localPath);
      }
    });
  }

  Future<int> _lengthOf(String localPath) async {
    try {
      return await File(localPath).length();
    } on FileSystemException {
      return 0;
    }
  }

  /// What [remotePath] holds, as it arrives, for handing straight on to
  /// another server. Listening to it again starts over.
  Stream<Uint8List> openRead(String remotePath) async* {
    try {
      await init();
      final file = await sftp.open(remotePath);
      try {
        final size = (await file.stat()).size ?? 0;
        yield* size > 0
            ? pipeDownload(
                length: size,
                read: (offset, length) =>
                    file.readBytes(offset: offset, length: length),
              ).handleError((Object error) => throw _mapError(error))
            : file.read(length: _unknownSizeReadCap);
      } finally {
        try {
          await file.close();
        } catch (_) {}
      }
    } catch (error) {
      if (_isConnectionError(error)) _invalidate();
      throw _mapError(error);
    }
  }

  /// [length] bytes of [remotePath] from [offset], fewer where it ends.
  Future<Uint8List> readRange(String remotePath, int offset, int length) {
    return _guard(() async {
      final file = await sftp.open(remotePath);
      try {
        return await file.readBytes(offset: offset, length: length);
      } finally {
        await file.close();
      }
    });
  }

  /// Pumps [source] into [onChunk] and stops the moment [cancel] fires,
  /// instead of at the next chunk - a transfer that has stalled would
  /// otherwise ignore Cancel for as long as the server stays silent.
  ///
  /// [failure] does the same for an error raised somewhere other than the
  /// stream - the local sink's, which surfaces on its own future.
  ///
  /// Pauses the subscription for a frame every few chunks, so the reader
  /// does not run ahead of the UI while it paints.
  Future<void> _drain(
    Stream<Uint8List> source, {
    required void Function(Uint8List chunk) onChunk,
    CancelToken? cancel,
    Future<Object>? failure,
  }) async {
    final done = Completer<void>();
    var chunkCount = 0;
    late final StreamSubscription<Uint8List> subscription;
    subscription = source.listen(
      (chunk) {
        try {
          onChunk(chunk);
        } catch (error, stack) {
          if (!done.isCompleted) done.completeError(error, stack);
          return;
        }
        if (++chunkCount % 8 == 0) {
          subscription.pause(Future<void>.delayed(Duration.zero));
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!done.isCompleted) done.completeError(error, stack);
      },
      onDone: () {
        if (!done.isCompleted) done.complete();
      },
      cancelOnError: true,
    );
    unawaited(
      cancel?.whenCancelled.then((_) {
        if (!done.isCompleted) done.completeError(cancel.reason);
      }),
    );
    unawaited(
      failure?.then((error) {
        if (!done.isCompleted) done.completeError(error);
      }),
    );
    try {
      await done.future;
    } finally {
      await subscription.cancel();
    }
  }

  /// Waits [_localWriteTimeout] for a local sink operation. Timing one out
  /// abandons it, and an abandoned future that fails later has no listener
  /// left - which reaches the top-level zone as a crash - so its error is
  /// claimed here as well.
  Future<void> _bounded(Future<void> operation) {
    unawaited(operation.catchError((_) {}));
    return operation.timeout(_localWriteTimeout);
  }

  Future<void> _deleteQuietly(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  /// Reads a small remote text file whole, trimmed - built for the agent's
  /// own tiny state files (`cwd`, `boot_id`), not general-purpose downloads.
  /// Bails past a few KB rather than trusting an arbitrary remote path to
  /// stay small.
  Future<String> readSmallTextFile(String path) {
    return _guard(() async {
      final file = await sftp.open(path);
      try {
        final bytes = <int>[];
        await for (final chunk in file.read()) {
          bytes.addAll(chunk);
          if (bytes.length > 8192) break;
        }
        return utf8.decode(bytes, allowMalformed: true).trim();
      } finally {
        await file.close();
      }
    });
  }

  /// Writes [source] to [remotePath] through a temporary name, so a failed or
  /// cancelled upload never leaves half a file where the real one was; the
  /// new file keeps the permissions of the one it replaces ([_replaceFile]).
  /// [totalSize] is only for progress and may be unknown. A
  /// [FileSystemException] from [source] reads as the local side failing.
  /// A file that was not there yet gets [permissions].
  ///
  /// The bytes go out through [pipeUpload], which keeps the screen drawing
  /// and the terminal answering meanwhile. With no total size to reach, a
  /// final progress call is forced at the end, since the throttled one may be
  /// up to 80ms stale.
  Future<void> uploadStream(
    Stream<List<int>> source,
    String remotePath, {
    int? totalSize,
    int? permissions,
    void Function(int sent, int? total)? onProgress,
    CancelToken? cancel,
  }) async {
    final known = totalSize != null && totalSize > 0 ? totalSize : null;
    await _guard(() async {
      cancel?.throwIfCancelled();
      await _replaceFile(remotePath, newPermissions: permissions, (file) async {
        var uploaded = 0;
        var lastReported = DateTime.fromMillisecondsSinceEpoch(0);
        try {
          await pipeUpload(
            source: source,
            cancel: cancel,
            write: (data, offset) => file.writeBytes(data, offset: offset),
            onSent: (sent) {
              uploaded = sent;
              final now = DateTime.now();
              if ((known != null && sent >= known) ||
                  now.difference(lastReported) >=
                      const Duration(milliseconds: 80)) {
                lastReported = now;
                onProgress?.call(sent, known);
              }
            },
          );
          if (known == null) onProgress?.call(uploaded, null);
        } on FileSystemException {
          throw Exception('sftp.errors.uploadReadError');
        }
      });
    });
  }

  /// Puts what [write] sends where [remotePath] is, through a temporary file
  /// renamed over it, so a write cut short never leaves half a file there.
  ///
  /// The new file stands in for the old one: it takes over the owner, group
  /// and permissions ([_keepAccess]) before anything is written to it, so
  /// what only its owner could read is at no point open to others. A symlink
  /// stays, and the file it leads to is the one replaced.
  ///
  /// With [orInPlace], the whole of what [write] sends, a file whose owner or
  /// permissions a new one cannot take over, or whose folder takes no new
  /// files, is written over where it is instead. That keeps everything about
  /// it, but a connection lost meanwhile leaves it half written - fine for an
  /// editor that still holds the text, not for an upload.
  ///
  /// Where there was nothing, the file gets [newPermissions].
  Future<void> _replaceFile(
    String remotePath,
    Future<void> Function(SftpFile file) write, {
    Uint8List? orInPlace,
    int? newPermissions,
  }) async {
    final (target, existing) = await _followLinks(remotePath);
    final tempPath = '$target.tmp${DateTime.now().microsecondsSinceEpoch}';
    final SftpFile file;
    try {
      file = await sftp.open(
        tempPath,
        mode:
            SftpFileOpenMode.create |
            SftpFileOpenMode.write |
            SftpFileOpenMode.truncate,
      );
    } on SftpStatusError catch (error) {
      if (orInPlace == null ||
          existing == null ||
          error.code != SftpStatusCode.permissionDenied) {
        rethrow;
      }
      return _writeInPlace(target, orInPlace);
    }
    var succeeded = false;
    var inPlace = false;
    try {
      final access =
          existing ??
          (newPermissions == null
              ? null
              : SftpFileAttrs(mode: SftpFileMode.value(newPermissions)));
      final kept = access == null || await _keepAccess(file, access);
      if (kept || orInPlace == null) {
        await write(file);
        await file.close();
        await sftp.rename(tempPath, target);
        succeeded = true;
      } else {
        inPlace = true;
      }
    } finally {
      if (!succeeded) {
        try {
          await file.close();
        } catch (_) {}
        await _removeTemporary(tempPath);
      }
    }
    if (inPlace) await _writeInPlace(target, orInPlace!);
  }

  /// Puts [content] into [target] itself. The file is only cut to length once
  /// everything is in it, so on a full disk what was there can be put back in
  /// the room it already has. A file that may be written but not read cannot
  /// be, and is emptied first.
  Future<void> _writeInPlace(String target, Uint8List content) async {
    final SftpFile file;
    final Uint8List before;
    try {
      file = await sftp.open(
        target,
        mode: SftpFileOpenMode.read | SftpFileOpenMode.write,
      );
    } on SftpStatusError catch (error) {
      if (error.code != SftpStatusCode.permissionDenied) rethrow;
      return _emptyAndWrite(target, content);
    }
    var cut = true;
    try {
      before = await file.readBytes();
      try {
        await file.writeBytes(content);
      } on SftpStatusError {
        await file.writeBytes(before);
        await _cutTo(file, before.length);
        rethrow;
      }
      if (content.length < before.length) {
        cut = await _cutTo(file, content.length);
      }
    } finally {
      await file.close();
    }
    if (!cut) await _emptyAndWrite(target, content);
  }

  Future<bool> _cutTo(SftpFile file, int length) async {
    try {
      await file.setStat(SftpFileAttrs(size: length));
      return true;
    } on SftpStatusError {
      return false;
    }
  }

  Future<void> _emptyAndWrite(String target, Uint8List content) async {
    final file = await sftp.open(
      target,
      mode: SftpFileOpenMode.write | SftpFileOpenMode.truncate,
    );
    try {
      await file.writeBytes(content);
    } finally {
      await file.close();
    }
  }

  /// The file [path] leads to and what is there now, null for nothing yet.
  /// Links are read one at a time instead of asking the server for the real
  /// path, which not every server resolves them in.
  Future<(String, SftpFileAttrs?)> _followLinks(String path) async {
    const maxLinks = 40;
    var current = path;
    for (var i = 0; i <= maxLinks; i++) {
      final attrs = await _lstatOrNull(current);
      if (attrs == null || !attrs.isSymbolicLink) return (current, attrs);
      final link = await sftp.readlink(current);
      current = link.startsWith('/')
          ? link
          : current.substring(0, current.lastIndexOf('/') + 1) + link;
    }
    throw SftpStatusError(SftpStatusCode.failure, 'too many links');
  }

  /// Gives [file] the owner, group and permissions of [existing]. False when
  /// the server refused some of it - only root hands a file to another user.
  /// A group that could not be kept gets no more than everybody else has:
  /// its permissions were meant for other people.
  Future<bool> _keepAccess(SftpFile file, SftpFileAttrs existing) async {
    final mode = existing.mode;
    if (mode == null) return true;

    Future<bool> set(SftpFileAttrs attrs) async {
      try {
        await file.setStat(attrs);
        return true;
      } on SftpStatusError {
        return false;
      }
    }

    SftpFileAttrs? made;
    try {
      made = await file.stat();
    } on SftpStatusError {
      made = null;
    }

    final (uid, gid) = (existing.userID, existing.groupID);
    var ownerKept = true;
    var groupKept = true;
    if (made != null &&
        uid != null &&
        gid != null &&
        (made.userID != uid || made.groupID != gid)) {
      ownerKept = groupKept = await set(
        SftpFileAttrs(userID: uid, groupID: gid),
      );
      if (!ownerKept) {
        groupKept =
            made.groupID == gid ||
            made.userID != uid &&
                await set(SftpFileAttrs(userID: made.userID, groupID: gid));
      }
    }

    const all = FilePermissions.all;
    const others = 0x7;
    var permissions = mode.value & all;
    if (!groupKept) {
      permissions = permissions & ~(others << 3) | (permissions & others) << 3;
    }
    final madeMode = made?.mode;
    final modeKept =
        madeMode != null && madeMode.value & all == permissions ||
        await set(SftpFileAttrs(mode: SftpFileMode.value(permissions)));
    return ownerKept && groupKept && modeKept;
  }

  Future<void> deletePath(String remotePath, {bool isDirectory = false}) {
    return _guard(() => _deleteEntry(remotePath, isDirectory: isDirectory));
  }

  /// [isDirectory] is only a hint: a listing can mislabel an entry (symlinks,
  /// servers that answer with sparse attributes), so the real type is checked
  /// whenever the first attempt fails.
  Future<void> _deleteEntry(
    String path, {
    required bool isDirectory,
    void Function()? onRemoved,
  }) async {
    if (!isDirectory) {
      try {
        await sftp.remove(path);
        onRemoved?.call();
        return;
      } on SftpStatusError catch (error) {
        if (error.code == SftpStatusCode.noSuchFile) return;
        final attrs = await _lstatOrNull(path);
        if (attrs == null) return;
        if (!attrs.isDirectory) rethrow;
      }
    }
    await _deleteDirectoryRecursive(path, onRemoved);
  }

  Future<SftpFileAttrs?> _lstatOrNull(String path) async {
    try {
      return await sftp.stat(path, followLink: false);
    } catch (_) {
      return null;
    }
  }

  String _childPath(String parent, String name) =>
      parent.endsWith('/') ? '$parent$name' : '$parent/$name';

  /// Empties and removes [path]. An empty directory goes in one `rmdir`
  /// call; anything else falls through to clearing it out first. If the
  /// caller said directory but the server disagrees, a plain remove is
  /// tried before reporting the listing failure - which is the real story
  /// if that second attempt fails too, so it is what gets rethrown. A
  /// symlink child is unlinked, never followed, since deleting through one
  /// would wipe a directory the user never selected.
  Future<void> _deleteDirectoryRecursive(
    String path,
    void Function()? onRemoved,
  ) async {
    try {
      await sftp.rmdir(path);
      onRemoved?.call();
      return;
    } on SftpStatusError catch (error) {
      if (error.code == SftpStatusCode.noSuchFile) return;
      if (error.code != SftpStatusCode.failure) rethrow;
    }

    final List<SftpName> entries;
    try {
      entries = await sftp.listdir(path);
    } catch (_) {
      try {
        await sftp.remove(path);
        return;
      } catch (_) {}
      rethrow;
    }
    var processed = 0;
    for (final entry in entries) {
      if (entry.filename == '.' || entry.filename == '..') continue;
      final childPath = _childPath(path, entry.filename);
      final isChildDirectory =
          entry.attr.isDirectory && !entry.attr.isSymbolicLink;
      await _deleteEntry(
        childPath,
        isDirectory: isChildDirectory,
        onRemoved: onRemoved,
      );
      if (++processed % 16 == 0) await Future<void>.delayed(Duration.zero);
    }

    await sftp.rmdir(path);
    onRemoved?.call();
  }

  /// Every file and directory under [path], depth first, with paths relative
  /// to it. Symlinked directories are listed but not descended into, so a
  /// loop cannot hang the walk - a symlink is followed once to see what it
  /// points at, and a link to a directory is skipped rather than copied
  /// recursively. An entry that is not a plain name is left out
  /// ([isEntryName]).
  ///
  /// A directory with thousands of children is one `listdir` call, so
  /// reporting only per directory can look stuck; the count is published as
  /// entries land, throttled to what a frame can show.
  Future<List<SftpWalkEntry>> walkDirectory(
    String path, {
    void Function(int found)? onProgress,
    CancelToken? cancel,
  }) {
    return _guard(() async {
      final entries = <SftpWalkEntry>[];
      final queue = <(String, String)>[(path, '')];
      final visited = <String>{};

      var lastReported = DateTime.fromMillisecondsSinceEpoch(0);
      void report() {
        final now = DateTime.now();
        if (now.difference(lastReported) < const Duration(milliseconds: 80)) {
          return;
        }
        lastReported = now;
        onProgress?.call(entries.length);
      }

      while (queue.isNotEmpty) {
        cancel?.throwIfCancelled();
        report();
        final (directory, relative) = queue.removeAt(0);
        if (!visited.add(directory)) continue;
        final children = await sftp.listdir(directory);
        for (final child in children) {
          if (!isEntryName(child.filename)) continue;
          final childPath = _childPath(directory, child.filename);
          final childRelative = relative.isEmpty
              ? child.filename
              : '$relative/${child.filename}';
          final isDirectory =
              child.attr.isDirectory && !child.attr.isSymbolicLink;
          var attrs = child.attr;
          if (child.attr.isSymbolicLink && !child.attr.isDirectory) {
            final target = await _statOrNull(childPath);
            if (target?.isDirectory ?? false) continue;
            attrs = target ?? SftpFileAttrs(size: child.attr.size);
          }
          entries.add(
            SftpWalkEntry(
              remotePath: childPath,
              relativePath: childRelative,
              isDirectory: isDirectory,
              size: attrs.size,
              permissions: permissionsOf(attrs),
            ),
          );
          if (isDirectory) queue.add((childPath, childRelative));
          report();
        }
        await Future<void>.delayed(Duration.zero);
      }
      onProgress?.call(entries.length);
      return entries;
    });
  }

  Future<SftpFileAttrs?> _statOrNull(String path) async {
    try {
      return await sftp.stat(path);
    } catch (_) {
      return null;
    }
  }

  Future<void> rename(String oldPath, String newPath) {
    return _guard(() => sftp.rename(oldPath, newPath));
  }

  Future<bool>? _commandsAvailable;
  bool? _commandsKnown;

  /// False once this server has shown it runs no commands - an account locked
  /// to SFTP. Null until something has asked.
  bool? get canRunCommands => _commandsKnown;

  /// Copies or moves [from] to [to] on the server; nothing passes through the
  /// device. [to] must not exist yet, or a folder lands inside it - unless
  /// [replace] says to put it in place of what is there.
  ///
  /// What is replaced is only set aside until the new one is in place, and
  /// put back if that fails: deleting it first would lose both.
  ///
  /// Only a copy can be cancelled, and then leaves nothing behind. [onBytes]
  /// hears how much of a single file is there.
  Future<void> transferEntry(
    String from,
    String to, {
    required bool move,
    bool replace = false,
    CancelToken? cancel,
    void Function(int bytes, int total)? onBytes,
  }) {
    return _guard(() async {
      final aside = replace ? await _setAside(to) : null;
      if (aside == null && await _lstatOrNull(to) != null) {
        throw Exception('sftp.errors.alreadyExists');
      }
      try {
        if (move) {
          await _move(from, to);
        } else {
          await _copy(from, to, cancel: cancel, onBytes: onBytes);
        }
        if (aside != null && await _lstatOrNull(to) == null) {
          throw Exception('sftp.errors.failure');
        }
      } catch (_) {
        if (!move) await _deleteLeftover(to);
        if (aside != null) await _putBack(aside, to);
        rethrow;
      }
      if (aside == null) return;
      final attrs = await _lstatOrNull(aside);
      if (attrs == null) return;
      try {
        await _deleteTree(aside, shownAs: to, isDirectory: attrs.isDirectory);
      } catch (_) {
        await _keepUnderFreeName(aside, to);
        rethrow;
      }
    });
  }

  /// A rename, which is instant; across filesystems the server refuses one,
  /// and `mv` does the copy and delete there instead.
  Future<void> _move(String from, String to) async {
    try {
      await sftp.rename(from, to);
      return;
    } on SftpStatusError catch (error) {
      if (error.code != SftpStatusCode.failure &&
          error.code != SftpStatusCode.opUnsupported) {
        rethrow;
      }
    }
    await _runFileCommand(moveCommand(from, to), from);
  }

  Future<void> _copy(
    String from,
    String to, {
    CancelToken? cancel,
    void Function(int bytes, int total)? onBytes,
  }) async {
    final source = onBytes == null ? null : await _statOrNull(from);
    final total = source == null || source.isDirectory ? 0 : source.size ?? 0;
    final polling = total == 0
        ? null
        : Timer.periodic(const Duration(milliseconds: 500), (_) async {
            final there = (await _statOrNull(to))?.size;
            if (there != null) onBytes!(there.clamp(0, total), total);
          });
    try {
      await _runFileCommand(copyCommand(from, to), from, cancel: cancel);
    } finally {
      polling?.cancel();
    }
  }

  static int _asideSerial = 0;

  /// A name beside [path] that nothing else uses.
  String _nameAside(String path) =>
      '$path.termphin-${DateTime.now().microsecondsSinceEpoch}-'
      '${_asideSerial++}';

  /// Renames what is at [path] out of the way. Null when nothing is there.
  Future<String?> _setAside(String path) async {
    if (await _lstatOrNull(path) == null) return null;
    final aside = _nameAside(path);
    await sftp.rename(path, aside);
    return aside;
  }

  /// Gives [aside] its name back. A move that failed half way may have left
  /// the only copy of some files at [path], so then both stay.
  Future<void> _putBack(String aside, String path) async {
    try {
      if (await _lstatOrNull(path) == null) {
        await sftp.rename(aside, path);
      } else {
        await _keepUnderFreeName(aside, path);
      }
    } catch (_) {}
  }

  /// Names [aside] after [path], the way a second copy of it would be.
  Future<void> _keepUnderFreeName(String aside, String path) async {
    try {
      final attrs = await _lstatOrNull(aside);
      if (attrs == null) return;
      final slash = path.lastIndexOf('/');
      final folder = slash <= 0 ? '/' : path.substring(0, slash);
      final taken = {
        for (final entry in await sftp.listdir(folder)) entry.filename,
      };
      final name = nextFreeName(
        path.substring(slash + 1),
        taken,
        isDirectory: attrs.isDirectory,
      );
      await sftp.rename(aside, _childPath(folder, name));
    } catch (_) {}
  }

  Future<void> _deleteLeftover(String path) async {
    try {
      final attrs = await _lstatOrNull(path);
      if (attrs == null) return;
      await _deleteTree(path, isDirectory: attrs.isDirectory);
    } catch (_) {}
  }

  /// What [stderr] comes down to: its first line, or the last of a Python
  /// traceback, where the error is.
  String _complaint(String stderr) {
    final lines = stderr.trim().split('\n');
    final line = lines.first.startsWith('Traceback') ? lines.last : lines.first;
    return line.trim();
  }

  /// Runs [command] and fails with the line it complained with.
  /// [cancel] works for a command made with [stoppable].
  Future<void> _runFileCommand(
    String command,
    String anyPath, {
    CancelToken? cancel,
  }) async {
    if (!await _probeCommands(anyPath)) {
      throw Exception('sftp.errors.noShell');
    }
    final result = await _exec(command, cancel: cancel);
    cancel?.throwIfCancelled();
    if (result.exitCode == 0) return;
    final said = _complaint(result.stderr);
    if (result.exitCode == null && said.isEmpty) return;
    throw RemoteCommandException(
      said.isNotEmpty ? said : 'exit ${result.exitCode}',
    );
  }

  /// Asked once per service. A failure to ask - the connection dropping -
  /// is not remembered as an answer.
  Future<bool> _probeCommands(String anyPath) {
    return _commandsAvailable ??= () async {
      try {
        final result = await _exec(
          execProbeCommand(anyPath),
        ).timeout(const Duration(seconds: 10));
        final available = result.stdout.contains(execProbeMarker);
        _commandsKnown = available;
        return available;
      } on TimeoutException {
        _commandsKnown = false;
        return false;
      } catch (_) {
        _commandsAvailable = null;
        rethrow;
      }
    }();
  }

  /// How long a stopped command gets to end before the channel is closed on
  /// it.
  static const _stopTimeout = Duration(seconds: 5);

  /// `runWithResult` leaves stdin open, and an account forced to
  /// `internal-sftp` then waits on it for an SFTP handshake forever. Closing
  /// it at once lets that exit. It stays open only for a command that listens
  /// there for [cancel]; [input] is written first.
  Future<({int? exitCode, String stdout, String stderr})> _exec(
    String command, {
    CancelToken? cancel,
    String? input,
  }) async {
    final result = await _execBytes(command, cancel: cancel, input: input);
    return (
      exitCode: result.exitCode,
      stdout: utf8.decode(result.stdout, allowMalformed: true),
      stderr: result.stderr,
    );
  }

  Future<({int? exitCode, Uint8List stdout, String stderr})> _execBytes(
    String command, {
    CancelToken? cancel,
    String? input,
  }) async {
    final session = await (await _client()).execute(command);
    if (input != null) session.stdin.add(utf8.encode(input));
    void closeInput() => unawaited(session.stdin.close().catchError((_) {}));
    if (cancel == null) {
      closeInput();
    } else {
      unawaited(
        cancel.whenCancelled.then((_) async {
          try {
            session.stdin.add(utf8.encode('\n'));
            await session.done.timeout(_stopTimeout);
          } catch (_) {
            session.close();
          }
        }),
      );
    }
    final out = session.stdout.fold(
      BytesBuilder(copy: false),
      (all, chunk) => all..add(chunk),
    );
    final err = session.stderr.fold(
      BytesBuilder(copy: false),
      (all, chunk) => all..add(chunk),
    );
    final [stdout, stderr] = await Future.wait([out, err]);
    await session.done;
    if (cancel != null) closeInput();
    final killed = session.exitSignal?.signalName;
    final said = utf8.decode(stderr.takeBytes(), allowMalformed: true);
    return (
      exitCode: session.exitCode ?? (killed == null ? null : -1),
      stdout: stdout.takeBytes(),
      stderr: killed != null && said.trim().isEmpty ? 'SIG$killed' : said,
    );
  }

  /// Whether commands run here at all, asking if nothing has yet.
  Future<bool> commandsRun(String anyPath) async {
    try {
      await init();
      return await _probeCommands(anyPath);
    } catch (_) {
      return false;
    }
  }

  /// Deletes [path], a folder with everything in it.
  ///
  /// A folder goes in one `rm` where the server runs commands: entry by entry
  /// costs a round trip each, minutes for a `node_modules`. It is renamed
  /// first, so `rm` is given a name only this folder ever had - on a server
  /// whose shell sees other folders than its SFTP does, it finds nothing and
  /// the slow way does it. [onProgress] hears the entries gone that way.
  /// Cancelled, what is still there gets its name back.
  Future<void> deleteTree(
    String path, {
    required bool isDirectory,
    CancelToken? cancel,
    void Function(int removed)? onProgress,
  }) => _guard(
    () => _deleteTree(
      path,
      isDirectory: isDirectory,
      cancel: cancel,
      onProgress: onProgress,
    ),
  );

  Future<void> _deleteTree(
    String path, {
    required bool isDirectory,
    String? shownAs,
    CancelToken? cancel,
    void Function(int removed)? onProgress,
  }) async {
    cancel?.throwIfCancelled();
    final attrs = isDirectory ? await _lstatOrNull(path) : null;
    if (attrs != null &&
        attrs.isDirectory &&
        !isWindowsSftpPath(path) &&
        !await _isEmptyFolderRemoved(path) &&
        await _probeCommands(path)) {
      final aside = _nameAside(path);
      var renamed = false;
      try {
        await sftp.rename(path, aside);
        renamed = true;
      } on SftpStatusError {
        renamed = false;
      }
      if (renamed) {
        try {
          await _runFileCommand(
            deleteTreeCommand(aside),
            aside,
            cancel: cancel,
          );
          if (await _lstatOrNull(aside) != null) {
            await _deleteSlowly(aside, true, cancel, onProgress);
          }
          return;
        } catch (error) {
          await _putBack(aside, path);
          if (error is! RemoteCommandException) rethrow;
          throw RemoteCommandException(
            error.message.replaceAll(aside, shownAs ?? path),
          );
        }
      }
    }
    await _deleteSlowly(path, isDirectory, cancel, onProgress);
  }

  Future<void> _deleteSlowly(
    String path,
    bool isDirectory,
    CancelToken? cancel,
    void Function(int removed)? onProgress,
  ) {
    var removed = 0;
    return _deleteEntry(
      path,
      isDirectory: isDirectory,
      onRemoved: () {
        cancel?.throwIfCancelled();
        onProgress?.call(++removed);
      },
    );
  }

  Future<bool> _isEmptyFolderRemoved(String path) async {
    try {
      await sftp.rmdir(path);
      return await _lstatOrNull(path) == null;
    } on SftpStatusError {
      return false;
    }
  }

  /// What has [query] in its name anywhere below [directory].
  ///
  /// `find` on the server where it runs commands. Elsewhere the folders are
  /// read one by one, [_foldersSearched] at most.
  Future<SftpMatches> search(
    String directory,
    String query, {
    required bool showHidden,
    CancelToken? cancel,
    int limit = 300,
  }) => _guard(() async {
    if (!isWindowsSftpPath(directory) && await _probeCommands(directory)) {
      final command = findCommand(
        directory,
        query,
        showHidden: showHidden,
        limit: limit + 1,
      );
      final result = await _execFreely(command, cancel);
      final paths = [
        for (final line in result.stdout.split('\n'))
          if (line.startsWith('./') && line.length > 2) line.substring(2),
      ];
      final entries = await Future.wait(
        paths.take(limit).map((path) => _entryAt(directory, path)),
      );
      return (entries: entries.nonNulls.toList(), more: paths.length > limit);
    }
    return _searchSlowly(directory, query, showHidden, cancel, limit);
  });

  static const _foldersSearched = 1000;

  Future<SftpName?> _entryAt(String directory, String relative) async {
    final attrs = await _lstatOrNull(_childPath(directory, relative));
    return attrs == null
        ? null
        : SftpName(filename: relative, longname: '', attr: attrs);
  }

  Future<SftpMatches> _searchSlowly(
    String directory,
    String query,
    bool showHidden,
    CancelToken? cancel,
    int limit,
  ) async {
    final wanted = query.toLowerCase();
    final found = <SftpName>[];
    final folders = [''];
    for (var i = 0; i < folders.length && i < _foldersSearched; i++) {
      cancel?.throwIfCancelled();
      final folder = folders[i];
      final List<SftpName> children;
      try {
        children = await sftp.listdir(
          folder.isEmpty ? directory : _childPath(directory, folder),
        );
      } on SftpStatusError {
        continue;
      }
      for (final child in children) {
        final name = child.filename;
        if (!isEntryName(name)) continue;
        if (!showHidden && name.startsWith('.')) continue;
        final relative = folder.isEmpty ? name : '$folder/$name';
        if (name.toLowerCase().contains(wanted)) {
          if (found.length == limit) return (entries: found, more: true);
          found.add(
            SftpName(
              filename: relative,
              longname: child.longname,
              attr: child.attr,
            ),
          );
        }
        if (child.attr.isDirectory) folders.add(relative);
      }
    }
    return (entries: found, more: folders.length > _foldersSearched);
  }

  /// [_exec] for a command that changes nothing: when cancelled it is told to
  /// stop, and not waited for.
  Future<({int? exitCode, String stdout, String stderr})> _execFreely(
    String command,
    CancelToken? cancel,
  ) {
    final running = _exec(command, cancel: cancel);
    return cancel?.race(running) ?? running;
  }

  /// The disk [path] is on, null on a server that does not tell.
  Future<ServerDisk?> diskOf(String path, {CancelToken? cancel}) =>
      _guard(() async {
        if (!await _probeCommands(path)) return null;
        if (isWindowsSftpPath(path)) {
          final result = await _execFreely(windowsDiskCommand(path), cancel);
          return parseWindowsDisk(path, result.stdout);
        }
        final result = await _execFreely(diskCommand(path), cancel);
        return parseDf(result.stdout);
      });

  /// How much everything below [path] takes, in bytes.
  Future<int> folderSize(String path, {CancelToken? cancel}) =>
      _guard(() async {
        if (await _probeCommands(path)) {
          final windows = isWindowsSftpPath(path);
          final result = await _execFreely(
            windows ? windowsFolderSizeCommand(path) : folderSizeCommand(path),
            cancel,
          );
          final said = RegExp(r'^(\d+)\s').firstMatch(result.stdout);
          if (said != null) return int.parse(said[1]!) * (windows ? 1 : 1024);
        }
        final entries = await walkDirectory(path, cancel: cancel);
        return entries.fold<int>(0, (sum, entry) => sum + (entry.size ?? 0));
      });

  /// Sets the permissions of [path] to the nine bits in [mode], and with
  /// [recursive] those of everything in it ([setModeTreeCommand]).
  Future<void> setPermissions(
    String path,
    int mode, {
    bool recursive = false,
  }) => _guard(() async {
    if (recursive) await _runFileCommand(setModeTreeCommand(path, mode), path);
    await sftp.setStat(path, SftpFileAttrs(mode: SftpFileMode.value(mode)));
  });

  /// Unpacks [archive] into a folder of its own beside it and answers with
  /// that folder's name: the archive's, or one like it that is free. Nothing
  /// of it stays when it fails or is cancelled.
  ///
  /// `site.tar.gz` with nothing but the folder `site` in it makes one folder,
  /// not one inside another.
  Future<String> extractArchive(String archive, {CancelToken? cancel}) =>
      _guard(() async {
        if (!await _probeCommands(archive)) {
          throw Exception('sftp.errors.noShell');
        }
        final slash = archive.lastIndexOf('/');
        final directory = slash <= 0 ? '/' : archive.substring(0, slash);
        final wanted = archiveStem(archive.substring(slash + 1));
        final name = await _makeFreeFolder(directory, wanted);
        final folder = _childPath(directory, name);
        try {
          await _runFileCommand(
            extractCommand(archive, folder),
            archive,
            cancel: isWindowsSftpPath(archive) ? null : cancel,
          );
        } catch (_) {
          await _deleteLeftover(folder);
          rethrow;
        }
        return _liftOnlyFolder(directory, name, wanted);
      });

  /// Puts the folder [wanted] in the place of the one in [directory] called
  /// [name], where that holds nothing else, and answers with the name it ends
  /// up with. All stays as it is where the server does not let it move.
  Future<String> _liftOnlyFolder(
    String directory,
    String name,
    String wanted,
  ) async {
    final folder = _childPath(directory, name);
    final aside = _nameAside(folder);
    try {
      final inside = [
        for (final entry in await sftp.listdir(folder))
          if (entry.filename != '.' && entry.filename != '..') entry,
      ];
      if (inside.length != 1 ||
          inside.single.filename != wanted ||
          !inside.single.attr.isDirectory) {
        return name;
      }
      await sftp.rename(_childPath(folder, wanted), aside);
    } on SftpError {
      return name;
    }
    try {
      await sftp.rmdir(folder);
    } on SftpError {
      await sftp.rename(aside, _childPath(folder, wanted));
      return name;
    }
    return _renameToFree(aside, directory, name, isDirectory: true);
  }

  /// Renames [from] to [wanted] in [directory], or to a name like it where
  /// that is taken, and answers with the name.
  Future<String> _renameToFree(
    String from,
    String directory,
    String wanted, {
    required bool isDirectory,
  }) async {
    final taken = {
      for (final entry in await sftp.listdir(directory)) entry.filename,
    };
    while (true) {
      final name = taken.contains(wanted)
          ? nextFreeName(wanted, taken, isDirectory: isDirectory)
          : wanted;
      final target = _childPath(directory, name);
      if (await _lstatOrNull(target) == null) {
        await sftp.rename(from, target);
        return name;
      }
      taken.add(name);
    }
  }

  /// Makes a folder in [directory] called [wanted], or like it where that is
  /// taken. Making it is what claims the name, so it is nobody else's.
  Future<String> _makeFreeFolder(String directory, String wanted) async {
    final taken = {
      for (final entry in await sftp.listdir(directory)) entry.filename,
    };
    while (true) {
      final name = taken.contains(wanted)
          ? nextFreeName(wanted, taken, isDirectory: true)
          : wanted;
      try {
        await sftp.mkdir(_childPath(directory, name));
        return name;
      } on SftpStatusError {
        if (await _lstatOrNull(_childPath(directory, name)) == null) rethrow;
        taken.add(name);
      }
    }
  }

  /// Packs [names], entries of [directory], into an archive there and answers
  /// with its name: [wanted], or one like it that is free.
  ///
  /// It is made under a name of its own and only renamed once whole, so what
  /// goes when it fails or is cancelled is never somebody else's file.
  Future<String> createArchive(
    String directory,
    List<String> names,
    String wanted, {
    required ArchiveFormat format,
    CancelToken? cancel,
  }) => _guard(() async {
    final making = _nameAside(_childPath(directory, '')) + format.extension;
    try {
      await _runFileCommand(
        compressCommand(directory, names, making, format: format),
        directory,
        cancel: isWindowsSftpPath(directory) ? null : cancel,
      );
      return await _renameToFree(making, directory, wanted, isDirectory: false);
    } catch (_) {
      await _deleteLeftover(making);
      rethrow;
    }
  });

  /// Reads [path] with sudo. Throws [RootRefused] when it wants a password,
  /// or another one than [password].
  Future<Uint8List> readAsRoot(String path, {String? password}) =>
      _guardRoot(path, () async {
        final said = await _runAsRoot(
          readAsRootCommand(path, withPassword: password != null),
          password,
        );
        return said;
      });

  /// Writes [content] into [path] with sudo, which stays the file it was.
  /// [size] is how long it is now, as SFTP sees it.
  ///
  /// The text goes up as a file only this account can read, and root copies
  /// it over from there: it cannot travel on stdin, where the password is.
  Future<void> writeAsRoot(
    String path,
    String content, {
    String? password,
    int? size,
  }) => _guardRoot(path, () async {
    final home = await sftp.absolute('.');
    final temp = _childPath(
      home,
      '.termphin-save-${DateTime.now().microsecondsSinceEpoch}',
    );
    final file = await sftp.open(
      temp,
      mode:
          SftpFileOpenMode.create |
          SftpFileOpenMode.write |
          SftpFileOpenMode.exclusive,
    );
    try {
      try {
        await file.setStat(
          SftpFileAttrs(mode: const SftpFileMode.value(0x180)),
        );
        await file.writeBytes(utf8.encode(content));
      } finally {
        await file.close();
      }
      await _runAsRoot(
        writeAsRootCommand(
          temp,
          path,
          size: size,
          withPassword: password != null,
        ),
        password,
      );
    } finally {
      await _removeTemporary(temp);
    }
  });

  /// [_guard], letting a [RootRefused] through as it is.
  Future<T> _guardRoot<T>(String path, Future<T> Function() body) async {
    RootRefused? refused;
    final result = await _guard<T?>(() async {
      if (isWindowsSftpPath(path) || !await _probeCommands(path)) {
        throw Exception('sftp.errors.noShell');
      }
      try {
        return await body();
      } on RootRefused catch (error) {
        refused = error;
        return null;
      }
    });
    if (refused case final error?) throw error;
    return result as T;
  }

  /// What [command] printed after [rootMarker].
  Future<Uint8List> _runAsRoot(String command, String? password) async {
    final result = await _execBytes(
      command,
      input: password == null ? null : '$password\n',
    );
    final head = utf8.encode('$rootMarker\n');
    final out = result.stdout;
    final started =
        out.length >= head.length &&
        listEquals(Uint8List.sublistView(out, 0, head.length), head);
    final said = result.stderr
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty);
    if (started) {
      if (result.exitCode == 0) return Uint8List.sublistView(out, head.length);
      throw RemoteCommandException(
        said.firstOrNull ?? 'exit ${result.exitCode}',
      );
    }
    final complaint = said.join(' ');
    if (password == null && complaint.contains('password is required')) {
      throw const RootRefused(RootRefusal.needsPassword);
    }
    if (password != null &&
        (complaint.contains('try again') ||
            complaint.contains('incorrect password'))) {
      throw const RootRefused(RootRefusal.wrongPassword);
    }
    throw RemoteCommandException(said.firstOrNull ?? 'exit ${result.exitCode}');
  }

  Future<Uint8List> readFileBytes(String remotePath) {
    return _guard(() async {
      final size = (await sftp.stat(remotePath)).size ?? 0;
      final file = await sftp.open(remotePath);
      try {
        final builder = BytesBuilder(copy: false);
        int chunkCount = 0;
        await for (final chunk in file.read(
          length: size > 0 ? null : _unknownSizeReadCap,
        )) {
          builder.add(chunk);
          if (++chunkCount % 8 == 0) {
            await Future<void>.delayed(Duration.zero);
          }
        }
        return builder.takeBytes();
      } finally {
        await file.close();
      }
    });
  }

  /// Reads at most [maxBytes] from the start of [remotePath] - enough to tell
  /// what a file is without pulling the whole thing over the wire.
  Future<Uint8List> readFileHead(String remotePath, {int maxBytes = 8 * 1024}) {
    return _guard(() async {
      final file = await sftp.open(remotePath);
      try {
        final builder = BytesBuilder(copy: false);
        await for (final chunk in file.read(length: maxBytes)) {
          builder.add(chunk);
          if (builder.length >= maxBytes) break;
        }
        final bytes = builder.takeBytes();
        return bytes.length > maxBytes
            ? Uint8List.sublistView(bytes, 0, maxBytes)
            : bytes;
      } finally {
        await file.close();
      }
    });
  }

  Future<String> readFileString(String remotePath) async {
    final bytes = await readFileBytes(remotePath);
    return utf8.decode(bytes, allowMalformed: true);
  }

  /// Saves [content] over [remotePath], which stays the file it was: see
  /// [_replaceFile].
  Future<void> writeStringToFile(String remotePath, String content) {
    final bytes = utf8.encode(content);
    return _guard(
      () => _replaceFile(
        remotePath,
        (file) => file.writeBytes(bytes),
        orInPlace: bytes,
      ),
    );
  }

  /// Maps a raw I/O or SFTP exception to one of the `sftp.errors.*` keys the
  /// UI knows how to show.
  ///
  /// For a [FileSystemException] the reason lives on `osError` ("No space
  /// left on device", errno 28); `message` is only ever the operation that
  /// failed ("writeFrom failed").
  Exception _mapError(Object error) {
    if (error is RemoteCommandException) return error;
    if (error is Exception) {
      final msg = error.toString();
      if (msg.startsWith('Exception: sftp.errors.')) return error;
    }
    if (error is SftpStatusError) {
      return Exception(_mapSftpStatus(error.code, error.message));
    }
    if (error is SftpAbortError || error is SSHStateError) {
      return Exception('sftp.errors.connectionLost');
    }
    if (error is SftpError) {
      return Exception('sftp.errors.failure');
    }
    if (error is SSHSocketError || error is SSHChannelOpenError) {
      return Exception('sftp.errors.networkError');
    }
    if (error is FileSystemException) {
      const noSpaceErrno = 28;
      final osError = error.osError;
      if (osError?.errorCode == noSpaceErrno ||
          (osError?.message ?? error.message).contains('No space left')) {
        return Exception('sftp.errors.diskFull');
      }
      return Exception('sftp.errors.localWriteError');
    }
    if (error is SocketException) {
      return Exception('sftp.errors.networkError');
    }
    if (error is TimeoutException) {
      return Exception('sftp.errors.timeout');
    }
    return Exception('sftp.errors.generic');
  }

  String _mapSftpStatus(int code, String message) {
    return switch (code) {
      SftpStatusCode.noSuchFile => 'sftp.errors.notFound',
      SftpStatusCode.permissionDenied => 'sftp.errors.permissionDenied',
      SftpStatusCode.connectionLost => 'sftp.errors.connectionLost',
      SftpStatusCode.noConnection => 'sftp.errors.networkError',
      SftpStatusCode.failure =>
        message.toLowerCase().contains('lock')
            ? 'sftp.errors.fileLocked'
            : 'sftp.errors.failure',
      _ => 'sftp.errors.failure',
    };
  }
}
