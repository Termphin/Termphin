import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/strings.g.dart';
import '../../providers/transfer_queue_provider.dart';
import '../ui/confirm_dialog.dart';

/// What closing the tab [sessionId] would cut short, or null when nothing is
/// being transferred there.
String? transfersCutShort(WidgetRef ref, Translations t, String sessionId) {
  final left = ref
      .read(transferQueueProvider(sessionId))
      .jobs
      .where((job) => !job.isFinished)
      .length;
  return switch (left) {
    0 => null,
    1 => t.sftp.closeTransfersOne,
    _ => t.sftp.closeTransfersMany(count: left),
  };
}

/// Asks before a tab is closed over its transfers, which stop with it. True
/// to go on, without a question when there are none.
Future<bool> confirmCloseOverTransfers(
  BuildContext context,
  WidgetRef ref,
  String sessionId,
) async {
  final t = Translations.of(context);
  final message = transfersCutShort(ref, t, sessionId);
  if (message == null) return true;
  return showConfirmDialog(
    context,
    title: t.sftp.closeTransfersTitle,
    message: message,
    confirmLabel: t.sftp.closeTransfersConfirm,
    destructive: true,
  );
}
