import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../app.dart';
import '../../i18n/strings.g.dart';
import '../../models/saved_password.dart';
import '../../providers/anonymize_provider.dart';
import '../../providers/saved_passwords_provider.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../services/ssh/ssh_prompts.dart';
import '../../theme/theme.dart';
import '../profiles/jump_host_sheet.dart';
import '../terminal/password_picker_sheet.dart';
import '../ui/app_dialog.dart';

/// Puts a keyboard-interactive round in front of the user.
///
/// This is how a 2FA code, a PAM password or an expired-password change
/// reaches the person who can answer it. Like the host key prompt it is
/// raised from the SSH layer, so it goes through the root navigator; with no
/// navigator there is nobody to ask and the round is cancelled rather than
/// answered with blanks, which is what used to lock these servers out.
Future<List<String>?> showKeyboardInteractivePrompt(
  KeyboardInteractiveRequest request,
) async {
  final context = navigatorKey.currentContext;
  if (context == null) return null;
  return showDialog<List<String>>(
    context: context,
    animationStyle: AppTheme.popUpAnimation,
    barrierDismissible: false,
    builder: (ctx) => _KeyboardInteractiveDialog(request: request),
  );
}

class _KeyboardInteractiveDialog extends ConsumerStatefulWidget {
  const _KeyboardInteractiveDialog({required this.request});

  final KeyboardInteractiveRequest request;

  @override
  ConsumerState<_KeyboardInteractiveDialog> createState() =>
      _KeyboardInteractiveDialogState();
}

/// The server says whether an answer is a secret. Honour it rather than
/// assuming: a one-time code is often echoed, and a hidden field makes it
/// needlessly hard to type.
class _KeyboardInteractiveDialogState
    extends ConsumerState<_KeyboardInteractiveDialog> {
  bool _answered = false;

  late final List<TextEditingController> _controllers = [
    for (final _ in widget.request.questions) TextEditingController(),
  ];

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  /// The dialog answers once. A second tap - Cancel hit twice, or hit as the
  /// route is already going - would pop a navigator with nothing left on it,
  /// which throws rather than doing nothing.
  void _close(List<String>? answers) {
    if (_answered || !mounted) return;
    _answered = true;
    Navigator.of(context).pop(answers);
  }

  void _submit() =>
      _close([for (final controller in _controllers) controller.text]);

  /// Answers question [index] with a saved password, and the round with it
  /// when that was all it asked.
  Future<void> _useSaved(int index, List<SavedPassword> saved) async {
    final picked = await pickSavedPassword(context, saved: saved);
    if (picked == null || !mounted) return;
    _controllers[index].text = picked.secret;
    if (_controllers.length == 1) _submit();
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final request = widget.request;
    final saved = ref.watch(savedPasswordsProvider).value ?? const [];
    final machine = request.machine;
    final anonymize = ref.watch(anonymizeProvider);
    String shown(String text) => anonymize && machine != null
        ? anonymizeConnectionLog([text], machine).single
        : text;
    final heading = shown(request.name.trim());
    final instruction = shown(request.instruction.trim());

    return AppDialog(
      title: heading.isEmpty ? t.keyboardInteractive.title : heading,
      content: Padding(
        padding: const EdgeInsets.only(top: AppTheme.space8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (machine != null) ...[
              Text(
                anonymize
                    ? IdentityAnonymizer.name(machine.id)
                    : machine.name.isEmpty
                    ? machine.host
                    : machine.name,
                style: colors.uiStyle.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(
                jumpHostAddress(machine, anonymize: anonymize),
                style: colors.uiStyle.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: AppTheme.space16),
            ],
            if (instruction.isNotEmpty) ...[
              Text(instruction, style: colors.uiStyle),
              const SizedBox(height: AppTheme.space16),
            ],
            for (var i = 0; i < request.questions.length; i++) ...[
              if (i > 0) const SizedBox(height: AppTheme.space12),
              TextField(
                controller: _controllers[i],
                autofocus: i == 0,
                onTapOutside: (_) =>
                    FocusManager.instance.primaryFocus?.unfocus(),
                obscureText: !request.questions[i].echo,
                textInputAction: i == request.questions.length - 1
                    ? TextInputAction.done
                    : TextInputAction.next,
                onSubmitted: i == request.questions.length - 1
                    ? (_) => _submit()
                    : null,
                decoration: InputDecoration(
                  labelText: request.questions[i].prompt.trim().isEmpty
                      ? t.keyboardInteractive.fallbackPrompt
                      : shown(request.questions[i].prompt.trim()),
                  suffixIcon: request.questions[i].echo || saved.isEmpty
                      ? null
                      : IconButton(
                          tooltip: t.passwords.useSaved,
                          icon: const Icon(PhosphorIconsRegular.password),
                          onPressed: () => unawaited(_useSaved(i, saved)),
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
      confirm: AppDialogButton(
        label: t.keyboardInteractive.submit,
        onPressed: _submit,
      ),
      cancel: AppDialogButton(
        label: t.common.cancel,
        onPressed: () => _close(null),
      ),
    );
  }
}
