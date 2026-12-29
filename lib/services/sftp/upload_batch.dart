import 'cancel_token.dart';
import 'download_service.dart';
import 'sftp_service.dart';
import 'upload_plan.dart';

/// A local file and where on the server it goes.
typedef PlannedUpload = ({LocalUpload file, String remotePath});

/// Uploads [files] one after another as one transfer, behind one
/// notification.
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
      var bytesBefore = 0;
      for (final (index, (:file, :remotePath)) in files.indexed) {
        cancel.throwIfCancelled();
        void report(int bytes) {
          final progress = TransferProgress(
            label: file.name,
            itemIndex: index + 1,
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

        report(bytesBefore);
        var fileSent = 0;
        await sftp.uploadStream(
          file.open(),
          remotePath,
          totalSize: sizes[index],
          cancel: cancel,
          onProgress: (sent, _) {
            fileSent = sent;
            report(bytesBefore + sent);
          },
        );
        bytesBefore += sizes[index] ?? fileSent;
        onLanded?.call(remotePath);
      }
    },
  );
}
