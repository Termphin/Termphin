import 'cancel_token.dart';
import 'download_service.dart';
import 'sftp_service.dart';
import 'transfer_pool.dart';
import 'upload_plan.dart';

/// A local file and where on the server it goes.
typedef PlannedUpload = ({LocalUpload file, String remotePath});

/// Uploads [files] as one transfer, behind one notification, small ones
/// several at a time ([runPooled]).
///
/// Progress is cumulative across the batch, so it never jumps back between
/// files. One file of unknown size makes the total unknown too, not smaller.
/// [folders] are remote folders created first, where missing, in the order
/// given. [onLanded] hears each folder and file once it is there: a batch that
/// fails or is cancelled half way still leaves those behind.
Future<void> uploadBatch({
  required SftpService sftp,
  required List<PlannedUpload> files,
  List<String> folders = const [],
  required String label,
  required String completeTarget,
  required CancelToken cancel,
  required TransferProgressCallback onProgress,
  void Function(String remotePath)? onLanded,
  bool showAndroidComplete = true,
}) async {
  final sizes = [for (final upload in files) await upload.file.length()];
  final total = sizes.contains(null)
      ? null
      : sizes.nonNulls.fold<int>(0, (sum, size) => sum + size);
  await TransferNotification.runUpload(
    label: label,
    completeTarget: completeTarget,
    fileCount: files.length,
    cancel: cancel,
    showAndroidComplete: showAndroidComplete,
    body: (reportNotification) async {
      for (final folder in folders) {
        cancel.throwIfCancelled();
        reportNotification(null);
        if (!await sftp.exists(folder)) await sftp.createDirectory(folder);
        onLanded?.call(folder);
      }
      final sent = List.filled(files.length, 0);
      var bytes = 0;
      void count(int index, int now) {
        bytes += now - sent[index];
        sent[index] = now;
      }

      var landed = 0;
      void report(String name) {
        final progress = TransferProgress(
          label: name,
          itemIndex: landed < files.length ? landed + 1 : landed,
          itemCount: files.length,
          bytes: bytes,
          totalBytes: total,
          fraction: total == null || total <= 0
              ? null
              : (bytes / total).clamp(0.0, 1.0),
        );
        onProgress(progress);
        reportNotification(
          progress.fraction,
          label: progress.label,
          itemIndex: progress.itemIndex,
          itemCount: progress.itemCount,
        );
      }

      await runPooled(
        files.indexed,
        cancel: cancel,
        isSmall: (entry) =>
            (sizes[entry.$1] ?? kSmallFileLimit) < kSmallFileLimit,
        work: (entry) async {
          final (index, (:file, :remotePath)) = entry;
          report(file.name);
          await sftp.uploadStream(
            file.open(),
            remotePath,
            totalSize: sizes[index],
            cancel: cancel,
            onProgress: (now, _) {
              count(index, now);
              report(file.name);
            },
          );
          count(index, sizes[index] ?? sent[index]);
          landed++;
          onLanded?.call(remotePath);
        },
      );
    },
  );
}
