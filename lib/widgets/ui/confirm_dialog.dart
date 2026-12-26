import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../theme/theme.dart';
import 'app_dialog.dart';

/// Asks the user to confirm an action: [title], [message], a cancel button
/// and a [confirmLabel] button. True only when the confirm button was
/// pressed; dismissing the dialog counts as cancelling.
///
/// A [destructive] action - deleting, ending, overwriting - draws its
/// confirm button in the palette's error colour, so every dialog that can
/// lose something looks the same.
///
/// The confirm button has the focus when the dialog opens, so with a
/// keyboard Enter confirms and Esc - which dismisses the dialog - cancels,
/// as a dialog asked for by a key should be answerable by one.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
  bool destructive = false,
}) async {
  final t = Translations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    animationStyle: AppTheme.popUpAnimation,
    builder: (ctx) => AppDialog(
      title: title,
      content: Text(message),
      confirm: AppDialogButton(
        label: confirmLabel,
        destructive: destructive,
        autofocus: true,
        onPressed: () => Navigator.pop(ctx, true),
      ),
      cancel: AppDialogButton(
        label: cancelLabel ?? t.common.cancel,
        onPressed: () => Navigator.pop(ctx, false),
      ),
    ),
  );
  return confirmed ?? false;
}
