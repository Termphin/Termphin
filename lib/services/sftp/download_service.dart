import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../i18n/strings.g.dart';
import '../../utils/platform_info.dart';
import '../platform/ios_background_task.dart';
import '../platform/local_notifications_service.dart';
import 'cancel_token.dart';
import 'download_location.dart';
import 'download_resume.dart';
import 'local_names.dart';
import 'sftp_service.dart';
import 'transfer_pool.dart';

/// What ended up in the Downloads folder, so the caller can say so and offer
/// to open it.
class SavedDownload {
  const SavedDownload({required this.fileName, this.uri, this.fileCount = 1});

  final String fileName;

  /// Content URI of the saved file, when the platform handed one back.
  final String? uri;

  /// How many files were written (more than one for a folder, or for a
  /// selection of several entries).
  final int fileCount;
}

/// What a transfer is busy with. Listing a big folder happens before any byte
/// moves and can take a while; saying so is the difference between "working"
/// and "hung".
enum TransferPhase { scanning, transferring }

/// How far along a transfer is. [bytes] counts the whole transfer, not the
/// file currently in flight, so it never jumps backwards and a rate computed
/// from it stays steady across a folder.
///
/// [totalBytes] and [fraction] are null when nothing knows the size up front,
/// which is what a server reporting no sizes leaves the transfer with.
class TransferProgress {
  const TransferProgress({
    required this.label,
    this.phase = TransferPhase.transferring,
    this.itemIndex = 1,
    this.itemCount = 1,
    this.bytes = 0,
    this.totalBytes,
    this.fraction,
  });

  final TransferPhase phase;

  /// Name of the file being transferred right now.
  final String label;

  /// 1-based position in a multi-item transfer.
  final int itemIndex;
  final int itemCount;

  final int bytes;
  final int? totalBytes;

  /// 0..1 across everything, or null while it cannot be known.
  final double? fraction;
}

typedef TransferProgressCallback = void Function(TransferProgress progress);

/// One entry the user picked out of a listing.
class SftpEntryRef {
  const SftpEntryRef({
    required this.name,
    required this.isDirectory,
    this.size,
  });

  final String name;
  final bool isDirectory;
  final int? size;
}

class DownloadService {
  static const _channel = MethodChannel('dev.termphin.termphin/downloads');
  static const _iosLiveActivityChannel = MethodChannel(
    'dev.termphin.termphin/live_activities',
  );
  static final _rng = Random();
  static final Map<int, CancelToken> _activeDownloads = {};
  static bool _handlerInitialized = false;

  static void _ensureMethodCallHandler() {
    if (_handlerInitialized) return;
    _handlerInitialized = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'downloadCancelRequested') {
        final args = call.arguments;
        final id = args is int ? args : (args as Map?)?['id'] as int?;
        if (id != null) {
          _activeDownloads[id]?.cancel();
        }
      }
    });
    _iosLiveActivityChannel.setMethodCallHandler((call) async {
      if (call.method != 'transfersStopped') return;
      final ids = (call.arguments as Map?)?['ids'] as List?;
      for (final id in ids ?? const []) {
        _activeDownloads[id]?.interrupt();
      }
    });
  }

  /// Opens a previously saved download in whatever app handles it. A desktop
  /// has no share sheet worth the name, so there the file opens in whatever
  /// the system associates with it, as a double click would.
  static Future<void> openSavedDownload(
    SavedDownload download, {
    Rect? sharePositionOrigin,
  }) async {
    final uri = download.uri;
    if (uri == null) return;
    if (isAndroidPlatform) {
      await _channel.invokeMethod('openDownload', {
        'uri': uri,
        'fileName': download.fileName,
      });
    } else if (isDesktopPlatform) {
      if (await File(uri).exists()) await launchUrl(Uri.file(uri));
    } else {
      if (await File(uri).exists()) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(uri)],
            sharePositionOrigin: sharePositionOrigin,
          ),
        );
      }
    }
  }

  /// Shows a saved download in the system's file manager: its folder opens,
  /// which every desktop can do without knowing which file manager it runs.
  static Future<void> revealSavedDownload(SavedDownload download) async {
    final uri = download.uri;
    if (uri == null || !isDesktopPlatform) return;
    await launchUrl(Uri.directory(File(uri).parent.path));
  }

  static Future<SavedDownload> downloadSftpFile({
    required SftpService sftp,
    required String remotePath,
    required String fileName,
    TransferProgressCallback? onProgress,
    CancelToken? cancel,
    DownloadResume? resume,
  }) => IOSBackgroundTask.guard(
    'download',
    () => _downloadFile(
      sftp: sftp,
      remotePath: remotePath,
      fileName: fileName,
      onProgress: onProgress,
      cancel: cancel,
      resume: resume,
    ),
  );

  static Future<SavedDownload> _downloadFile({
    required SftpService sftp,
    required String remotePath,
    required String fileName,
    TransferProgressCallback? onProgress,
    CancelToken? cancel,
    DownloadResume? resume,
    bool announce = true,
    bool manageNotification = true,
  }) async {
    final effectiveCancel = cancel ?? CancelToken();
    final notification = manageNotification
        ? await TransferNotification.start(fileName, cancel: effectiveCancel)
        : null;

    try {
      final uri = await _fetch(
        sftp: sftp,
        remotePath: remotePath,
        fileName: fileName,
        tempDir: await getTemporaryDirectory(),
        resume: resume,
        cancel: effectiveCancel,
        onProgress: (received, total) {
          final fraction = _fractionOf(received, total);
          onProgress?.call(
            TransferProgress(
              label: fileName,
              bytes: received,
              totalBytes: total,
              fraction: fraction,
            ),
          );
          notification?.report(fraction);
        },
        save: (localPath) => _save(sourcePath: localPath, remoteName: fileName),
      );
      await notification?.complete(fileName, uri: uri, announce: announce);
      return SavedDownload(fileName: fileName, uri: uri);
    } catch (error) {
      await notification?.dismiss(error, announce: announce);
      rethrow;
    } finally {
      if (notification != null) {
        _activeDownloads.remove(notification.id);
      }
    }
  }

  static int _tempSerial = 0;

  /// Brings [remotePath] into a temporary file and hands it to [save], whose
  /// answer it returns. With [resume] a file saved by an earlier try is not
  /// asked for again, one it left unfinished is gone on with, and what is
  /// there when this fails stays for the next. Only a local disk in trouble
  /// gets its room back at once.
  static Future<String?> _fetch({
    required SftpService sftp,
    required String remotePath,
    required String fileName,
    required Directory tempDir,
    required DownloadResume? resume,
    required CancelToken? cancel,
    required void Function(int received, int? total) onProgress,
    required Future<String?> Function(String localPath) save,
    bool worthResuming = true,
  }) async {
    if (resume != null && resume.hasLanded(remotePath)) {
      return resume.landedAt(remotePath);
    }
    var localPath =
        '${tempDir.path}/download_${DateTime.now().microsecondsSinceEpoch}_'
        '${_tempSerial++}_${_sanitizeSegment(fileName)}';
    final resumable = resume != null && worthResuming;
    if (resumable) {
      localPath = await resume.target(
        remotePath,
        await sftp.stat(remotePath),
        fresh: localPath,
      );
    }
    var keep = false;
    try {
      await sftp.downloadFile(
        remotePath,
        localPath,
        cancel: cancel,
        resumable: resumable && resume.keeps(remotePath),
        onProgress: onProgress,
      );
      cancel?.throwIfCancelled();
      final saved = await save(localPath);
      resume?.landed(remotePath, saved);
      return saved;
    } catch (error) {
      final stoppedByUser =
          (cancel?.isCancelled ?? false) && !cancel!.isInterrupted;
      final storage =
          error is FileSystemException ||
          error.toString().contains('sftp.errors.diskFull') ||
          error.toString().contains('sftp.errors.localWriteError');
      keep = resumable && !stoppedByUser && !storage;
      rethrow;
    } finally {
      if (!keep || !resume!.keeps(remotePath)) {
        resume?.forget(remotePath);
        await _deleteQuietly(localPath);
      }
    }
  }

  /// Copies a folder into `Downloads/<folder>/…`, keeping its shape. The tree
  /// is listed first, which on a big folder is a long silence - hence the
  /// scanning phase, so the dialog says what it is waiting for.
  static Future<SavedDownload> downloadSftpDirectory({
    required SftpService sftp,
    required String remotePath,
    required String folderName,
    TransferProgressCallback? onProgress,
    CancelToken? cancel,
    DownloadResume? resume,
  }) => IOSBackgroundTask.guard(
    'download',
    () => _downloadDirectory(
      sftp: sftp,
      remotePath: remotePath,
      folderName: folderName,
      onProgress: onProgress,
      cancel: cancel,
      resume: resume,
    ),
  );

  static Future<SavedDownload> _downloadDirectory({
    required SftpService sftp,
    required String remotePath,
    required String folderName,
    TransferProgressCallback? onProgress,
    CancelToken? cancel,
    DownloadResume? resume,
    bool announce = true,
    bool manageNotification = true,
  }) async {
    final effectiveCancel = cancel ?? CancelToken();
    final notification = manageNotification
        ? await TransferNotification.start(folderName, cancel: effectiveCancel)
        : null;
    try {
      final saved = await _copyTree(
        sftp: sftp,
        remotePath: remotePath,
        folderName: folderName,
        tempDir: await getTemporaryDirectory(),
        notification: notification,
        onProgress: onProgress,
        cancel: effectiveCancel,
        resume: resume,
      );
      await notification?.complete(
        folderName,
        fileCount: saved.fileCount,
        uri: saved.uri,
        announce: announce,
      );
      return saved;
    } catch (error) {
      await notification?.dismiss(error, announce: announce);
      rethrow;
    } finally {
      if (notification != null) {
        _activeDownloads.remove(notification.id);
      }
    }
  }

  /// Downloads everything the user picked, one entry at a time, reporting the
  /// set as a single transfer.
  static Future<SavedDownload?> downloadSftpSelection({
    required SftpService sftp,
    required String parentPath,
    required List<SftpEntryRef> entries,
    required String multiFileLabel,
    TransferProgressCallback? onProgress,
    CancelToken? cancel,
    DownloadResume? resume,
  }) => IOSBackgroundTask.guard(
    'download',
    () => _downloadSelection(
      sftp: sftp,
      parentPath: parentPath,
      entries: entries,
      multiFileLabel: multiFileLabel,
      onProgress: onProgress,
      cancel: cancel,
      resume: resume,
    ),
  );

  /// Byte totals only mean anything when every entry announced one; a folder
  /// never does, so a mixed selection falls back to counting entries.
  static Future<SavedDownload?> _downloadSelection({
    required SftpService sftp,
    required String parentPath,
    required List<SftpEntryRef> entries,
    required String multiFileLabel,
    TransferProgressCallback? onProgress,
    CancelToken? cancel,
    DownloadResume? resume,
  }) async {
    if (entries.isEmpty) return null;
    if (entries.length == 1) {
      final single = entries.single;
      final remotePath = _joinPath(parentPath, single.name);
      return single.isDirectory
          ? _downloadDirectory(
              sftp: sftp,
              remotePath: remotePath,
              folderName: single.name,
              onProgress: onProgress,
              cancel: cancel,
              resume: resume,
            )
          : _downloadFile(
              sftp: sftp,
              remotePath: remotePath,
              fileName: single.name,
              onProgress: onProgress,
              cancel: cancel,
              resume: resume,
            );
    }

    final effectiveCancel = cancel ?? CancelToken();
    final notification = await TransferNotification.start(
      multiFileLabel,
      cancel: effectiveCancel,
      itemIndex: 1,
      itemCount: entries.length,
    );

    final total = entries.length;
    final knownTotal = entries.every((e) => !e.isDirectory && e.size != null)
        ? entries.fold<int>(0, (sum, e) => sum + (e.size ?? 0))
        : null;
    var bytesBefore = 0;
    SavedDownload? lastSaved;
    var savedCount = 0;

    try {
      for (var index = 0; index < entries.length; index++) {
        effectiveCancel.throwIfCancelled();
        final entry = entries[index];
        final remotePath = _joinPath(parentPath, entry.name);
        var entryBytes = 0;
        final initialFraction = knownTotal != null
            ? _fractionOf(bytesBefore, knownTotal)
            : (index / total).clamp(0.0, 1.0);
        notification.report(
          initialFraction,
          label: entry.name,
          itemIndex: index + 1,
          itemCount: total,
        );

        void report(TransferProgress inner) {
          entryBytes = inner.bytes;
          final overall = bytesBefore + inner.bytes;
          final fraction = knownTotal != null
              ? _fractionOf(overall, knownTotal)
              : ((index + (inner.fraction ?? 0)) / total).clamp(0.0, 1.0);
          onProgress?.call(
            TransferProgress(
              label: inner.label,
              phase: inner.phase,
              itemIndex: index + 1,
              itemCount: total,
              bytes: overall,
              totalBytes: knownTotal,
              fraction: fraction,
            ),
          );
          notification.report(
            fraction,
            label: inner.label,
            itemIndex: index + 1,
            itemCount: total,
          );
        }

        lastSaved = entry.isDirectory
            ? await _downloadDirectory(
                sftp: sftp,
                remotePath: remotePath,
                folderName: entry.name,
                onProgress: report,
                cancel: effectiveCancel,
                resume: resume,
                announce: false,
                manageNotification: false,
              )
            : await _downloadFile(
                sftp: sftp,
                remotePath: remotePath,
                fileName: entry.name,
                onProgress: report,
                cancel: effectiveCancel,
                resume: resume,
                announce: false,
                manageNotification: false,
              );
        bytesBefore += entryBytes;
        savedCount++;
      }

      if (lastSaved == null) {
        await notification.dismiss(const TransferCancelled(), announce: false);
        return null;
      }
      final saved = savedCount > 1
          ? SavedDownload(fileName: multiFileLabel, fileCount: savedCount)
          : lastSaved;
      await notification.complete(saved.fileName, fileCount: saved.fileCount);
      return saved;
    } catch (error) {
      await notification.dismiss(error);
      rethrow;
    } finally {
      _activeDownloads.remove(notification.id);
    }
  }

  /// Walks the tree and copies it, small files several at a time, keeping its
  /// shape under `Downloads/<folder>/…`. An empty tree still counts as done rather than
  /// as a failure the user has to interpret.
  static Future<SavedDownload> _copyTree({
    required SftpService sftp,
    required String remotePath,
    required String folderName,
    required Directory tempDir,
    required TransferNotification? notification,
    TransferProgressCallback? onProgress,
    CancelToken? cancel,
    DownloadResume? resume,
  }) async {
    final entries = await sftp.walkDirectory(
      remotePath,
      cancel: cancel,
      onProgress: (found) {
        onProgress?.call(
          TransferProgress(
            label: folderName,
            phase: TransferPhase.scanning,
            itemIndex: found,
          ),
        );
        notification?.report(null);
      },
    );
    cancel?.throwIfCancelled();
    final files = entries.where((entry) => !entry.isDirectory).toList();

    if (files.isEmpty) {
      return SavedDownload(fileName: folderName, fileCount: 0);
    }

    final knownTotal = files.every((file) => file.size != null)
        ? files.fold<int>(0, (sum, file) => sum + (file.size ?? 0))
        : null;
    final received = List.filled(files.length, 0);
    final shares = List.filled(files.length, 0.0);
    var bytes = 0;
    var shared = 0.0;
    var completed = 0;
    void report(int index, int now, double share) {
      bytes += now - received[index];
      received[index] = now;
      shared += share - shares[index];
      shares[index] = share;
      final fraction = knownTotal != null
          ? _fractionOf(bytes, knownTotal)
          : (shared / files.length).clamp(0.0, 1.0);
      final item = min(completed + 1, files.length);
      onProgress?.call(
        TransferProgress(
          label: files[index].relativePath,
          itemIndex: item,
          itemCount: files.length,
          bytes: bytes,
          totalBytes: knownTotal,
          fraction: fraction,
        ),
      );
      notification?.report(
        fraction,
        label: files[index].relativePath,
        itemIndex: item,
        itemCount: files.length,
      );
    }

    await runPooled(
      files.indexed,
      cancel: cancel,
      isSmall: (entry) => (entry.$2.size ?? kSmallFileLimit) < kSmallFileLimit,
      work: (entry) async {
        final (index, file) = entry;
        final segments = file.relativePath.split('/');
        final subDirectories = segments
            .sublist(0, segments.length - 1)
            .map(_sanitizeSegment)
            .join('/');
        await _fetch(
          sftp: sftp,
          remotePath: file.remotePath,
          fileName: segments.last,
          tempDir: tempDir,
          resume: resume,
          worthResuming: (file.size ?? 0) >= kSmallFileLimit,
          cancel: cancel,
          onProgress: (now, total) =>
              report(index, now, _fractionOf(now, total) ?? 0),
          save: (localPath) => _save(
            sourcePath: localPath,
            remoteName: segments.last,
            relativePath: [
              _sanitizeSegment(folderName),
              if (subDirectories.isNotEmpty) subDirectories,
            ].join('/'),
          ),
        );
        completed++;
        report(index, file.size ?? received[index], 1);
      },
    );

    return SavedDownload(
      fileName: _sanitizeSegment(folderName),
      fileCount: files.length,
    );
  }

  /// Writes one finished file out, into the folder the user picked if there is
  /// one. A grant that has gone stale since it was chosen falls back to the
  /// system Downloads folder rather than failing the transfer - the setting is
  /// dropped at the same time, so the next file does not retry a dead URI.
  ///
  /// [remoteName] and the parts of [relativePath] are the server's words, so
  /// both are made safe here, the one place that names a saved file, however
  /// the caller came by them.
  ///
  /// Several are saved at once, so a name is taken the moment it is found free:
  /// without a pause in between here, on one thread in Android's own code.
  static Future<String?> _save({
    required String sourcePath,
    required String remoteName,
    String? relativePath,
  }) async {
    final fileName = safeLocalName(remoteName);
    relativePath = relativePath?.split('/').map(safeLocalName).join('/');
    if (isAndroidPlatform) {
      final folder = await DownloadLocation.instance.current();
      try {
        return await _channel.invokeMethod<String>('saveToDownloads', {
          'sourcePath': sourcePath,
          'fileName': fileName,
          'relativePath': ?relativePath,
          'treeUri': ?folder?.uri,
        });
      } on PlatformException catch (error) {
        if (folder == null || error.code != 'FOLDER_UNAVAILABLE') rethrow;
        await DownloadLocation.instance.forget();
        return _channel.invokeMethod<String>('saveToDownloads', {
          'sourcePath': sourcePath,
          'fileName': fileName,
          'relativePath': ?relativePath,
        });
      }
    } else {
      final sub = relativePath != null && relativePath.isNotEmpty
          ? '/$relativePath'
          : '';
      final Directory base;
      if (isDesktopPlatform) {
        base = await DownloadLocation.instance.desktopTarget();
      } else {
        final docsDir = await getApplicationDocumentsDirectory();
        base = Directory('${docsDir.path}/Downloads');
      }
      final targetDir = Directory('${base.path}$sub');
      targetDir.createSync(recursive: true);
      final destFile = _uniqueLocalFile(targetDir, fileName)..createSync();
      try {
        await File(sourcePath).copy(destFile.path);
      } catch (_) {
        await _deleteQuietly(destFile.path);
        rethrow;
      }
      return destFile.path;
    }
  }

  static File _uniqueLocalFile(Directory dir, String name) {
    var candidate = File('${dir.path}/$name');
    if (!candidate.existsSync()) return candidate;

    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot) : '';
    var counter = 1;
    while (candidate.existsSync()) {
      candidate = File('${dir.path}/$base ($counter)$ext');
      counter++;
    }
    return candidate;
  }

  static double? _fractionOf(int done, int? total) {
    if (total == null || total <= 0) return null;
    return (done / total).clamp(0.0, 1.0);
  }

  static String _joinPath(String parent, String name) =>
      parent.endsWith('/') ? '$parent$name' : '$parent/$name';

  static Future<void> _deleteQuietly(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  /// Keeps a remote name usable as an Android Downloads path segment.
  static String _sanitizeSegment(String segment) {
    final cleaned = segment.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    return safeLocalName(cleaned);
  }
}

/// Reports progress updates (with optional per-item label and index) to the
/// active [TransferNotification].
typedef TransferNotificationReporter =
    void Function(
      double? fraction, {
      String? label,
      int? itemIndex,
      int? itemCount,
    });

/// Whether a [TransferNotification] tracks a download from or an upload to
/// the remote host.
enum TransferNotificationDirection { download, upload }

/// The Android Live Update / iOS Live Activity notification that mirrors a
/// transfer. Torn down on every exit path - a stuck ongoing notification
/// outlives the app and there is no way for the user to clear it.
class TransferNotification {
  TransferNotification._(
    this.id,
    this.title,
    this.direction, {
    int? itemIndex,
    int? itemCount,
  }) : _currentLabel = title,
       _itemIndex = itemIndex,
       _itemCount = itemCount;

  final int id;
  final String title;
  final TransferNotificationDirection direction;
  String _currentLabel;
  int? _itemIndex;
  int? _itemCount;
  int _lastPercent = -1;
  bool _finished = false;
  final Stopwatch _sinceAdvance = Stopwatch()..start();

  /// How often iOS hears that a transfer is still moving. It ends one that
  /// has gone quiet in the background, and the steps the notification takes
  /// can be minutes apart in a big file.
  static const _advanceEvery = Duration(milliseconds: 500);

  bool get _isUpload => direction == TransferNotificationDirection.upload;

  String _subtitleFor(int percent) {
    final current = _itemIndex;
    final total = _itemCount;
    if (total != null && total > 1 && current != null) {
      return switch ((_isUpload, percent <= 0)) {
        (true, true) => t.notifications.transferUploadingItem(
          current: current,
          total: total,
        ),
        (true, false) => t.notifications.transferUploadingItemPercent(
          current: current,
          total: total,
          percent: percent,
        ),
        (false, true) => t.notifications.transferDownloadingItem(
          current: current,
          total: total,
        ),
        (false, false) => t.notifications.transferDownloadingItemPercent(
          current: current,
          total: total,
          percent: percent,
        ),
      };
    }
    return switch ((_isUpload, percent <= 0)) {
      (true, true) => t.notifications.transferUploading,
      (true, false) => t.notifications.transferUploadingPercent(
        percent: percent,
      ),
      (false, true) => t.notifications.transferDownloading,
      (false, false) => t.notifications.transferDownloadingPercent(
        percent: percent,
      ),
    };
  }

  String _shortTextFor(int percent) {
    final arrow = _isUpload ? '↑' : '↓';
    return percent <= 0 ? '$arrow …' : '$arrow $percent%';
  }

  Map<String, Object?> _progressPayload(int percent) => {
    'id': id,
    'fileName': _currentLabel,
    'progress': percent,
    'subtitle': _subtitleFor(percent),
    'shortText': _shortTextFor(percent),
    'channelName': t.notifications.downloadProgressChannelName,
    'channelDescription': t.notifications.downloadProgressChannelDescription,
    'cancelLabel': t.common.cancel,
  };

  static bool get _supportsLiveProgress => isAndroidPlatform || isIOSPlatform;

  static void _postNotification(String method, Map<String, Object?> args) {
    final channel = isAndroidPlatform
        ? DownloadService._channel
        : isIOSPlatform
        ? DownloadService._iosLiveActivityChannel
        : null;
    if (channel == null) return;
    unawaited(channel.invokeMethod<void>(method, args).catchError((_) {}));
  }

  static Future<TransferNotification> start(
    String title, {
    TransferNotificationDirection direction =
        TransferNotificationDirection.download,
    CancelToken? cancel,
    int? itemIndex,
    int? itemCount,
  }) async {
    DownloadService._ensureMethodCallHandler();
    final id = DownloadService._rng.nextInt(0x7FFFFFFF);
    if (cancel != null) {
      DownloadService._activeDownloads[id] = cancel;
    }
    final notification = TransferNotification._(
      id,
      title,
      direction,
      itemIndex: itemIndex,
      itemCount: itemCount,
    );
    if (_supportsLiveProgress) {
      _postNotification('showProgress', notification._progressPayload(0));
      notification._lastPercent = 0;
    }
    return notification;
  }

  /// Mirrors an upload batch onto the platform notification and tears it down
  /// on every exit path, cancelling [cancel] if the user taps the action.
  /// Holds an iOS background execution grant so an upload in flight can finish
  /// after leaving the app.
  static Future<void> runUpload({
    required String label,
    required String completeTarget,
    required int fileCount,
    required CancelToken cancel,
    bool showAndroidComplete = true,
    required Future<void> Function(TransferNotificationReporter report) body,
  }) => IOSBackgroundTask.guard('upload', () async {
    final notification = await TransferNotification.start(
      label,
      direction: TransferNotificationDirection.upload,
      cancel: cancel,
      itemIndex: fileCount > 1 ? 1 : null,
      itemCount: fileCount > 1 ? fileCount : null,
    );
    try {
      await body(notification.report);
      await notification.complete(
        completeTarget,
        fileCount: fileCount,
        showAndroidComplete: showAndroidComplete,
      );
    } catch (error) {
      await notification.dismiss(error);
      rethrow;
    }
  });

  /// Android rate-limits notification updates, so this only posts every few
  /// percent unless the active file or item index changed. A null fraction
  /// keeps the last known percentage rather than pretending to advance.
  void report(
    double? fraction, {
    String? label,
    int? itemIndex,
    int? itemCount,
  }) {
    if (_finished || !_supportsLiveProgress) return;
    if (isIOSPlatform && _sinceAdvance.elapsed >= _advanceEvery) {
      _sinceAdvance.reset();
      _postNotification('advance', {'id': id, 'fraction': fraction});
    }
    final nextLabel = label ?? _currentLabel;
    final nextIndex = itemIndex ?? _itemIndex;
    final nextCount = itemCount ?? _itemCount;
    final itemChanged =
        nextLabel != _currentLabel ||
        nextIndex != _itemIndex ||
        nextCount != _itemCount;
    _currentLabel = nextLabel;
    _itemIndex = nextIndex;
    _itemCount = nextCount;

    if (fraction == null) {
      if (!itemChanged) return;
      _postNotification(
        'showProgress',
        _progressPayload(_lastPercent.clamp(0, 100)),
      );
      return;
    }

    final percent = (fraction * 100).round().clamp(0, 100);
    if (!itemChanged && (percent < _lastPercent + 3 || percent >= 100)) return;
    final shownPercent = percent >= 100 ? _lastPercent.clamp(0, 99) : percent;
    _lastPercent = shownPercent;
    _postNotification('showProgress', _progressPayload(shownPercent));
  }

  /// [announce] is false for one entry of a selection, which posts a single
  /// notification for the whole batch instead - the local notification carries
  /// a fixed id, so one per entry would overwrite itself down to whichever
  /// file happened to finish last. The platform channel below is unaffected:
  /// each entry has always had its own native notification.
  Future<void> complete(
    String fileName, {
    int fileCount = 1,
    String? uri,
    bool announce = true,
    bool showAndroidComplete = true,
  }) async {
    if (_finished) return;
    _finished = true;
    DownloadService._activeDownloads.remove(id);
    if (announce) {
      await LocalNotificationsService.instance.showTransferComplete(
        fileName: fileName,
        fileCount: fileCount,
        isUpload: _isUpload,
      );
    }
    if (!_supportsLiveProgress) return;
    if (isAndroidPlatform && !showAndroidComplete) {
      _postNotification('cancelNotification', {'id': id});
      return;
    }
    _postNotification('showComplete', {
      'id': id,
      'fileName': fileName,
      'uri': uri,
      'channelName': t.notifications.downloadCompleteChannelName,
      'channelDescription': t.notifications.downloadCompleteChannelDescription,
      'savedLabel': _isUpload
          ? t.notifications.uploadSaved
          : t.notifications.downloadSaved,
    });
  }

  /// [error] is positional and required so that a caller cannot omit it and
  /// silently report a cancellation as a failure.
  Future<void> dismiss(Object? error, {bool announce = true}) async {
    if (_finished) return;
    _finished = true;
    DownloadService._activeDownloads.remove(id);
    if (announce &&
        error is! TransferCancelled &&
        error is! TransferInterrupted) {
      await LocalNotificationsService.instance.showTransferFailed(
        fileName: title,
        isUpload: _isUpload,
      );
    }
    if (!_supportsLiveProgress) return;
    _postNotification('cancelNotification', {
      'id': id,
      if (isIOSPlatform) 'failed': error is! TransferCancelled,
    });
  }
}
