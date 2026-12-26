import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/ssh_key.dart';
import '../../theme/theme.dart';
import '../ui/app_dialog.dart';
import '../ui/clipboard_and_links.dart';

/// A freshly made key is no use until the server knows it, so every place
/// that makes one says where the public half goes and hands it over.
///
/// With [offerCopy] it also offers to put it there; completes with true when
/// that was picked, for the caller to open the sheet that does it.
Future<bool> showPublicKeyDialog(
  BuildContext context,
  SshKey key, {
  bool offerCopy = false,
}) async {
  final t = Translations.of(context);
  final copy = await showDialog<bool>(
    context: context,
    animationStyle: AppTheme.popUpAnimation,
    builder: (ctx) => AppDialog(
      title: t.keys.keyCreatedTitle,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.keys.keyCreatedInstructions,
            style: Theme.of(ctx).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppTheme.space12),
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.space12,
              AppTheme.space4,
              AppTheme.space4,
              AppTheme.space4,
            ),
            decoration: BoxDecoration(
              color: ctx.colors.surfaceOffset,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppTheme.space8,
                    ),
                    child: SelectableText(
                      key.publicKeyOpenSSH,
                      style: ctx.colors.monoSmall,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: t.common.copy,
                  iconSize: AppTheme.icon20,
                  color: ctx.colors.primary,
                  icon: const Icon(PhosphorIconsRegular.copy),
                  onPressed: () => copyToClipboard(ctx, key.publicKeyOpenSSH),
                ),
              ],
            ),
          ),
        ],
      ),
      confirm: offerCopy
          ? AppDialogButton(
              label: t.keys.copyToServer,
              onPressed: () => Navigator.pop(ctx, true),
            )
          : AppDialogButton(
              label: t.common.done,
              onPressed: () => Navigator.pop(ctx),
            ),
      cancel: offerCopy
          ? AppDialogButton(
              label: t.common.done,
              onPressed: () => Navigator.pop(ctx),
            )
          : null,
    ),
  );
  return copy ?? false;
}
