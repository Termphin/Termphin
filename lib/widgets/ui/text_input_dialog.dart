import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../theme/theme.dart';
import 'app_dialog.dart';

/// Asks for one line of text - a new name, a folder, a file. Returns the
/// trimmed text when [confirmLabel] is pressed or the field is submitted and
/// [validator] (if any) accepts it; null when cancelled.
///
/// [obscure] is for a secret - a passphrase - which is hidden as it is
/// typed and returned exactly as typed: a space at either end of one is
/// part of it.
///
/// The controller is disposed a frame late: the dialog's exit transition can
/// still rebuild the field for a frame after the route is popped, and
/// disposing synchronously would trip "TextEditingController used after
/// being disposed".
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initialValue = '',
  String? labelText,
  String? hintText,
  FormFieldValidator<String>? validator,
  bool obscure = false,
  bool digitsOnly = false,
}) async {
  final t = Translations.of(context);
  final controller = TextEditingController(text: initialValue);
  final formKey = GlobalKey<FormState>();

  void submit(BuildContext ctx) {
    if (formKey.currentState?.validate() ?? false) {
      Navigator.of(ctx).pop(obscure ? controller.text : controller.text.trim());
    }
  }

  final result = await showDialog<String>(
    context: context,
    animationStyle: AppTheme.popUpAnimation,
    builder: (ctx) => AppDialog(
      title: title,
      content: Form(
        key: formKey,
        child: Padding(
          padding: const EdgeInsets.only(top: AppTheme.space8),
          child: TextFormField(
            controller: controller,
            autofocus: true,
            obscureText: obscure,
            keyboardType: digitsOnly ? TextInputType.number : null,
            inputFormatters: [
              if (digitsOnly) FilteringTextInputFormatter.digitsOnly,
            ],
            autocorrect: !obscure,
            enableSuggestions: !obscure,
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            decoration: InputDecoration(
              labelText: labelText,
              hintText: hintText,
            ),
            validator: validator,
            onFieldSubmitted: (_) => submit(ctx),
          ),
        ),
      ),
      confirm: AppDialogButton(
        label: confirmLabel,
        onPressed: () => submit(ctx),
      ),
      cancel: AppDialogButton(
        label: t.common.cancel,
        onPressed: () => Navigator.of(ctx).pop(),
      ),
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  return result;
}
