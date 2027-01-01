import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../theme/theme.dart';

/// "Save" at the end of a form's title bar, the same in every form: greyed
/// out while [onPressed] is null, a spinner while [saving].
class FormSaveAction extends StatelessWidget {
  const FormSaveAction({
    super.key,
    required this.onPressed,
    this.saving = false,
    this.label,
  });

  final VoidCallback? onPressed;
  final bool saving;

  /// Instead of "Save", where nothing is saved.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(right: AppTheme.space12),
      child: saving
          ? const SizedBox(
              width: AppTheme.icon20,
              height: AppTheme.icon20,
              child: CircularProgressIndicator(
                strokeWidth: AppTheme.strokeWide,
              ),
            )
          : TextButton(
              onPressed: onPressed,
              child: Text(
                label ?? Translations.of(context).common.save,
                style: TextStyle(
                  color: onPressed == null
                      ? colors.textTertiary
                      : colors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: AppTheme.font15,
                ),
              ),
            ),
    );
  }
}
