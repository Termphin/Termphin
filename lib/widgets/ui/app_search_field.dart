import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../theme/theme.dart';

/// The search box at the top of a list screen.
///
/// The machines list and the snippets list had grown their own copies of the
/// same forty lines - same magnifying glass, same vertical padding, same
/// clear button - so a change to one silently left the other behind.
///
/// [trailing] is for whatever a screen wants next to the clear button (a sort
/// menu, say); the clear button appears on its own as soon as there is text.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.clearTooltip,
    required this.onChanged,
    this.focusNode,
    this.trailing,
    this.autofocus = false,
    this.onSubmitted,
    this.textInputAction,
    this.dense = false,
  });

  final TextEditingController controller;
  final String hint;
  final String clearTooltip;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final Widget? trailing;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final clearButton = controller.text.isEmpty
        ? null
        : IconButton(
            tooltip: clearTooltip,
            onPressed: () {
              controller.clear();
              onChanged('');
            },
            icon: Icon(
              PhosphorIconsRegular.x,
              size: AppTheme.icon16,
              color: context.colors.textTertiary,
            ),
          );

    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      textInputAction: textInputAction,
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textAlignVertical: TextAlignVertical.center,
      decoration: InputDecoration(
        fillColor: context.colors.surfaceCard,
        hintText: hint,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(
          vertical: dense ? AppTheme.space10 : AppTheme.space16,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(
            left: AppTheme.space14,
            right: AppTheme.space10,
          ),
          child: Icon(
            PhosphorIconsRegular.magnifyingGlass,
            size: AppTheme.icon18,
            color: context.colors.textTertiary,
          ),
        ),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: trailing == null
            ? clearButton
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [?clearButton, trailing!],
              ),
      ),
    );
  }
}
