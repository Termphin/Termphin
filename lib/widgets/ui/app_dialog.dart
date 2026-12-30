import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import 'app_card.dart';
import 'app_choice_row.dart';
import 'app_divider.dart';
import 'modal_actions.dart';

/// One button of an [AppDialog].
class AppDialogButton {
  const AppDialogButton({
    required this.label,
    required this.onPressed,
    this.key,
    this.destructive = false,
    this.autofocus = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? key;

  /// Drawn in the palette's error colour.
  final bool destructive;
  final bool autofocus;
}

/// The one dialog: a [title], what it is about, and its buttons, as a rule
/// no more than two.
///
/// Every dialog is as wide as the next one, and its buttons share that width
/// on a phone: [confirm] filled, [cancel] outlined before it. When either
/// label is too long for half the width they go one above the other instead,
/// [confirm] first. On a desktop they keep their own width at the right (see
/// [ModalActions]).
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.content,
    this.icon,
    this.confirm,
    this.alternative,
    this.cancel,
  });

  final String title;
  final Widget content;

  /// Drawn before the title.
  final Widget? icon;
  final AppDialogButton? confirm;

  /// Another way to go on than [confirm], outlined between the two. The three
  /// then go one above the other on a phone, and the dialog is wide enough
  /// for all of them in a row on a desktop.
  final AppDialogButton? alternative;
  final AppDialogButton? cancel;

  static const double _maxWidth = 400;
  static const double _wideMaxWidth = 520;
  static const double _inset = AppTheme.space24;
  static const double _padding = AppTheme.space20;
  static const double _buttonGap = AppTheme.space10;
  static const double _buttonPadding = AppTheme.space12;

  static double _contentWidth(BuildContext context) =>
      math.min(MediaQuery.sizeOf(context).width - _inset * 2, _maxWidth) -
      _padding * 2;

  bool _fitsHalf(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          fontFamily: AppTheme.uiFamily,
          fontSize: AppTheme.font14,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width + _buttonPadding * 2 <=
        (_contentWidth(context) - _buttonGap) / 2;
  }

  Widget _filled(BuildContext context, AppDialogButton button) {
    final colors = context.colors;
    return FilledButton(
      key: button.key,
      autofocus: button.autofocus,
      onPressed: button.onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: button.destructive ? colors.error : null,
        padding: isDesktopPlatform
            ? null
            : const EdgeInsets.symmetric(horizontal: _buttonPadding),
      ),
      child: Text(button.label, textAlign: TextAlign.center),
    );
  }

  Widget _outlined(BuildContext context, AppDialogButton button) {
    final colors = context.colors;
    return OutlinedButton(
      key: button.key,
      autofocus: button.autofocus,
      onPressed: button.onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: button.destructive ? colors.error : null,
        side: BorderSide(color: colors.surfaceBorderStrong),
        minimumSize: isDesktopPlatform ? null : const Size(0, 48),
        padding: isDesktopPlatform
            ? null
            : const EdgeInsets.symmetric(horizontal: _buttonPadding),
      ),
      child: Text(button.label, textAlign: TextAlign.center),
    );
  }

  @override
  Widget build(BuildContext context) {
    final confirm = this.confirm;
    final cancel = this.cancel;
    final alternative = this.alternative;
    final maxWidth = alternative != null && isDesktopPlatform
        ? _wideMaxWidth
        : _maxWidth;
    final primary = confirm != null
        ? _filled(context, confirm)
        : cancel != null
        ? _outlined(context, cancel)
        : null;
    final sideBySide =
        confirm != null &&
        cancel != null &&
        alternative == null &&
        _fitsHalf(context, confirm.label) &&
        _fitsHalf(context, cancel.label);
    return AlertDialog(
      insetPadding: const EdgeInsets.all(_inset),
      titlePadding: const EdgeInsets.fromLTRB(
        _padding,
        AppTheme.space24,
        _padding,
        AppTheme.space10,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: _padding),
      actionsPadding: const EdgeInsets.all(_padding),
      title: icon == null
          ? Text(title)
          : Row(
              children: [
                icon!,
                const SizedBox(width: AppTheme.space10),
                Expanded(child: Text(title)),
              ],
            ),
      content: SizedBox(
        width: maxWidth - _padding * 2,
        child: SingleChildScrollView(child: content),
      ),
      actions: [
        if (primary != null)
          SizedBox(
            width: maxWidth - _padding * 2,
            child: ModalActions(
              layout: sideBySide
                  ? ModalActionsLayout.sideBySide
                  : ModalActionsLayout.stacked,
              gap: _buttonGap,
              primary: primary,
              alternative: alternative != null
                  ? _outlined(context, alternative)
                  : null,
              secondary: confirm != null && cancel != null
                  ? _outlined(context, cancel)
                  : null,
            ),
          ),
      ],
    );
  }
}

/// One answer of [showChoiceDialog].
class DialogChoice<T> {
  const DialogChoice({
    required this.value,
    required this.label,
    required this.hint,
    required this.icon,
    this.key,
    this.destructive = false,
  });

  final T value;
  final String label;

  /// What picking it does.
  final String hint;
  final IconData icon;
  final Key? key;
  final bool destructive;
}

/// Asks a question with more than one way to go on: each of [choices] is a
/// row that says what it does, and a tap on it answers. Null when cancelled.
Future<T?> showChoiceDialog<T>(
  BuildContext context, {
  required String title,
  required String message,
  required List<DialogChoice<T>> choices,
}) {
  final t = Translations.of(context);
  return showDialog<T>(
    context: context,
    animationStyle: AppTheme.popUpAnimation,
    builder: (ctx) => AppDialog(
      title: title,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(message),
          const SizedBox(height: AppTheme.space16),
          AppCard.fields(
            elevated: true,
            children: [
              for (final (index, choice) in choices.indexed) ...[
                if (index > 0) const AppDivider(),
                AppChoiceRow(
                  key: choice.key,
                  label: choice.label,
                  hint: choice.hint,
                  icon: choice.icon,
                  destructive: choice.destructive,
                  onTap: () => Navigator.pop(ctx, choice.value),
                ),
              ],
            ],
          ),
        ],
      ),
      cancel: AppDialogButton(
        label: t.common.cancel,
        onPressed: () => Navigator.pop(ctx),
      ),
    ),
  );
}
