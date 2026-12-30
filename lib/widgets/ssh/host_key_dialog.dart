import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../app.dart';
import '../../i18n/strings.g.dart';
import '../../models/known_host.dart';
import '../../providers/anonymize_provider.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../services/app/manual_urls.dart';
import '../../services/ssh/ssh_prompts.dart';
import '../../theme/theme.dart';
import '../../utils/display_host.dart';
import '../settings/manual_link.dart';
import '../ui/app_dialog.dart';

/// Asks about a host key from outside any widget's context.
///
/// The question is raised by `SshService` mid-handshake, which has no context
/// of its own, so this reaches for the root navigator the same way the rest
/// of the app's context-less UI does. No navigator means no way to ask, and
/// an unanswerable question is a no, which is the safe end of the guess. Not dismissible by a stray
/// tap outside: a key that is not the pinned one is exactly the moment
/// nothing should be decided by accident.
Future<HostKeyAnswer> showHostKeyPrompt(HostKeyPromptRequest request) async {
  final context = navigatorKey.currentContext;
  if (context == null) return HostKeyAnswer.refuse;
  final answer = await showDialog<HostKeyAnswer>(
    context: context,
    animationStyle: AppTheme.popUpAnimation,
    barrierDismissible: false,
    builder: (ctx) => _HostKeyDialog(request: request),
  );
  return answer ?? HostKeyAnswer.refuse;
}

/// Accepting a first key is the way on, so that button is the filled one. A
/// changed key is the other way round: staying away is what is offered first,
/// and accepting takes a deliberate reach for an outlined red one.
class _HostKeyDialog extends ConsumerWidget {
  const _HostKeyDialog({required this.request});

  final HostKeyPromptRequest request;

  bool get _changed => request.verdict == HostKeyVerdict.changed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final colors = context.colors;
    final accent = _changed ? colors.error : colors.primary;
    final anonymize = ref.watch(anonymizeProvider);
    final host = anonymize
        ? IdentityAnonymizer.host(request.host)
        : displayHost(request.host);

    final accept = AppDialogButton(
      label: _changed ? t.hostKey.acceptChanged : t.hostKey.accept,
      destructive: _changed,
      onPressed: () => Navigator.of(context).pop(HostKeyAnswer.always),
    );
    final reject = AppDialogButton(
      label: t.hostKey.reject,
      onPressed: () => Navigator.of(context).pop(HostKeyAnswer.refuse),
    );
    final once = AppDialogButton(
      label: t.hostKey.acceptOnce,
      destructive: _changed,
      onPressed: () => Navigator.of(context).pop(HostKeyAnswer.once),
    );

    return AppDialog(
      icon: Icon(
        _changed
            ? PhosphorIconsFill.warningOctagon
            : PhosphorIconsRegular.shieldCheck,
        color: accent,
        size: AppTheme.icon24,
      ),
      title: _changed ? t.hostKey.changedTitle : t.hostKey.newTitle,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t.hostKey.endpoint(host: host, port: '${request.port}'),
            style: colors.itemTitle,
          ),
          const SizedBox(height: AppTheme.space8),
          Text(
            _changed ? t.hostKey.changedBody : t.hostKey.newBody,
            style: colors.uiStyle,
          ),
          const SizedBox(height: AppTheme.space16),
          _Fingerprint(
            label: '${t.hostKey.fingerprintLabel} - ${request.keyType}',
            value: request.fingerprint,
            accent: accent,
          ),
          if (_changed && request.pinnedFingerprint != null) ...[
            const SizedBox(height: AppTheme.space8),
            _Fingerprint(
              label: t.hostKey.pinnedLabel,
              value: request.pinnedFingerprint!,
              accent: colors.textTertiary,
            ),
          ],
          const SizedBox(height: AppTheme.space12),
          Text(t.hostKey.verifyHint, style: colors.uiSmall),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => openManual(context, ManualPage.hostKeys),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              ),
              child: Text(t.manual.whatIsThis),
            ),
          ),
          if (_changed) ...[
            const SizedBox(height: AppTheme.space8),
            Text(
              t.hostKey.changedWarning,
              style: colors.uiStyle.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      confirm: _changed ? reject : accept,
      alternative: once,
      cancel: _changed ? accept : reject,
    );
  }
}

/// Monospace and wrapped rather than ellipsised - a fingerprint is only
/// useful if every character of it is on screen to compare.
class _Fingerprint extends StatelessWidget {
  const _Fingerprint({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppTheme.space12),
      decoration: BoxDecoration(
        color: colors.surfaceOffset,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: colors.uiSmall.copyWith(color: accent)),
          const SizedBox(height: AppTheme.space4),
          SelectableText(
            value,
            style: colors.monoStyle.copyWith(color: colors.textPrimary),
          ),
        ],
      ),
    );
  }
}
