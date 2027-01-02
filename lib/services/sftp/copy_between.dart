import '../../utils/sftp_path.dart';
import 'cancel_token.dart';
import 'download_service.dart';
import 'local_names.dart';
import 'remote_path.dart';
import 'sftp_service.dart';
import 'transfer_pool.dart';

/// Another machine a file can go to, as the session it is connected through.
class SftpPeer {
  const SftpPeer({required this.id, required this.name, required this.open});

  /// The machine's id.
  final String id;

  /// What it is called on screen.
  final String name;

  /// A file connection to it, for whoever asks to close.
  final SftpService Function() open;
}

/// One entry to copy: where it is, and the full path it gets there.
typedef CrossCopy = ({String from, String to, bool isFolder});

/// Copies [entries] from one machine to another, through this device but not
/// onto it: what is read goes straight on, small files several at a time.
/// What is new there gets the permissions it had, except to and from Windows,
/// where they say nothing.
///
/// [landed] holds the target paths an earlier try finished, which are left
/// alone, and takes in the ones this one does. [closed] does the same for the
/// folders made here that even their owner may not write to: they are open
/// only while files go into them.
Future<void> copyBetween({
  required SftpService source,
  required SftpService target,
  required List<CrossCopy> entries,
  required String label,
  required Set<String> landed,
  required Map<String, int> closed,
  required CancelToken cancel,
  required TransferProgressCallback onProgress,
}) async {
  final folders = <({String to, int? permissions})>[];
  final files = <({String from, String to, int? size, int? permissions})>[];
  int? kept(CrossCopy entry, int? permissions) =>
      isWindowsSftpPath(entry.from) || isWindowsSftpPath(entry.to)
      ? null
      : permissions;
  for (final entry in entries) {
    final attrs = await source.stat(entry.from);
    final permissions = kept(entry, permissionsOf(attrs));
    if (!entry.isFolder) {
      files.add((
        from: entry.from,
        to: entry.to,
        size: attrs.size,
        permissions: permissions,
      ));
      continue;
    }
    folders.add((to: entry.to, permissions: permissions));
    final inside = await source.walkDirectory(
      entry.from,
      cancel: cancel,
      onProgress: (found) => onProgress(
        TransferProgress(
          label: label,
          phase: TransferPhase.scanning,
          itemIndex: files.length + found,
        ),
      ),
    );
    final names = NamesForServer();
    final placed = {'': entry.to};
    for (final child in inside) {
      final cut = child.relativePath.lastIndexOf('/');
      final folder =
          placed[cut < 0 ? '' : child.relativePath.substring(0, cut)]!;
      final to = joinRemotePath(
        folder,
        names.take(folder, child.relativePath.substring(cut + 1)),
      );
      if (child.isDirectory) placed[child.relativePath] = to;
      final permissions = kept(entry, child.permissions);
      if (child.isDirectory) {
        folders.add((to: to, permissions: permissions));
      } else {
        files.add((
          from: child.remotePath,
          to: to,
          size: child.size,
          permissions: permissions,
        ));
      }
    }
  }

  const ownerAll = 0x1C0;
  try {
    for (final (:to, :permissions) in folders) {
      cancel.throwIfCancelled();
      if (closed[to] case final permissions?) {
        await _trySetPermissions(target, to, permissions | ownerAll);
        continue;
      }
      if (await target.exists(to)) continue;
      await target.createDirectory(to);
      if (permissions == null) continue;
      await _trySetPermissions(target, to, permissions | ownerAll);
      if (permissions & ownerAll != ownerAll) {
        closed[to] = permissions;
      }
    }

    final total = files.every((file) => file.size != null)
        ? files.fold<int>(0, (sum, file) => sum + file.size!)
        : null;
    final sent = List.filled(files.length, 0);
    var bytes = 0;
    var done = 0;
    void report(int index, int now) {
      bytes += now - sent[index];
      sent[index] = now;
      onProgress(
        TransferProgress(
          label: files[index].to.split('/').last,
          itemIndex: done < files.length ? done + 1 : done,
          itemCount: files.length,
          bytes: bytes,
          totalBytes: total,
          fraction: total == null || total == 0
              ? null
              : (bytes / total).clamp(0.0, 1.0),
        ),
      );
    }

    await runPooled(
      files.indexed,
      cancel: cancel,
      isSmall: (entry) => (entry.$2.size ?? kSmallFileLimit) < kSmallFileLimit,
      work: (entry) async {
        final (index, file) = entry;
        if (!landed.contains(file.to)) {
          report(index, 0);
          await target.uploadStream(
            source.openRead(file.from),
            file.to,
            totalSize: file.size,
            permissions: file.permissions,
            cancel: cancel,
            onProgress: (now, _) => report(index, now),
          );
          landed.add(file.to);
        }
        done++;
        report(index, file.size ?? sent[index]);
      },
    );
  } finally {
    for (final MapEntry(key: to, value: permissions)
        in closed.entries.toList().reversed) {
      if (!await _trySetPermissions(target, to, permissions)) break;
    }
  }
}

/// A server that keeps its own permissions still takes the files, and one that
/// answers nothing does not hold up the end of the copy. Returns whether it
/// went well.
Future<bool> _trySetPermissions(
  SftpService target,
  String folder,
  int permissions,
) async {
  try {
    await target
        .setPermissions(folder, permissions)
        .timeout(const Duration(seconds: 5));
    return true;
  } catch (_) {
    return false;
  }
}
