import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/ssh_key.dart';
import '../../theme/theme.dart';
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
    builder: (ctx) => AlertDialog(
      title: Text(t.keys.keyCreatedTitle),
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
            padding: const EdgeInsets.all(AppTheme.space10),
            decoration: BoxDecoration(
              color: ctx.colors.backgroundPrimary,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              border: Border.all(color: ctx.colors.surfaceBorder),
            ),
            child: SelectableText(
              key.publicKeyOpenSSH,
              style: ctx.colors.monoSmall,
            ),
          ),
          if (offerCopy) ...[
            const SizedBox(height: AppTheme.space16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(
                  PhosphorIconsRegular.hardDrives,
                  size: AppTheme.icon18,
                ),
                label: Text(t.keys.copyToServer),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => copyToClipboard(ctx, key.publicKeyOpenSSH),
          child: Text(t.common.copy),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(t.common.done),
        ),
      ],
    ),
  );
  return copy ?? false;
}
