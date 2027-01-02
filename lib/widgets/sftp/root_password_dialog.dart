import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/saved_password.dart';
import '../../providers/saved_passwords_provider.dart';
import '../../theme/theme.dart';
import '../terminal/password_picker_sheet.dart';
import '../ui/app_dialog.dart';

/// Asks for the password sudo wants, typed or picked from the saved ones, the
/// ones set for [profileId] first. Null when the user backed out. [wrong]
/// says that the last one was not accepted.
Future<String?> askRootPassword(
  BuildContext context, {
  required String profileId,
  required bool wrong,
}) => showDialog<String>(
  context: context,
  animationStyle: AppTheme.popUpAnimation,
  builder: (_) => _RootPasswordDialog(profileId: profileId, wrong: wrong),
);

class _RootPasswordDialog extends ConsumerStatefulWidget {
  const _RootPasswordDialog({required this.profileId, required this.wrong});

  final String profileId;
  final bool wrong;

  @override
  ConsumerState<_RootPasswordDialog> createState() =>
      _RootPasswordDialogState();
}

class _RootPasswordDialogState extends ConsumerState<_RootPasswordDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (_password.text.isEmpty) return;
    Navigator.of(context).pop(_password.text);
  }

  Future<void> _useSaved(List<SavedPassword> saved) async {
    final picked = await pickSavedPassword(
      context,
      saved: saved,
      profileId: widget.profileId,
    );
    if (picked != null && mounted) Navigator.of(context).pop(picked.secret);
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final saved = ref.watch(savedPasswordsProvider).value ?? const [];
    return AppDialog(
      title: t.editor.root.passwordTitle,
      content: Padding(
        padding: const EdgeInsets.only(top: AppTheme.space8),
        child: TextField(
          controller: _password,
          autofocus: true,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: t.editor.root.passwordLabel,
            errorText: widget.wrong ? t.editor.root.passwordWrong : null,
            suffixIcon: saved.isEmpty
                ? null
                : IconButton(
                    tooltip: t.passwords.useSaved,
                    icon: const Icon(PhosphorIconsRegular.password),
                    onPressed: () => unawaited(_useSaved(saved)),
                  ),
          ),
        ),
      ),
      confirm: AppDialogButton(
        label: t.keyboardInteractive.submit,
        onPressed: _submit,
      ),
      cancel: AppDialogButton(
        label: t.common.cancel,
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}
