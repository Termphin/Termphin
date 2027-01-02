import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart' as re;

import '../../i18n/strings.g.dart';
import '../../theme/theme.dart';
import '../terminal/special_keys_toolbar.dart' show toolbarSchemeFromTheme;
import '../terminal/toolbar_key_button.dart';

/// The characters code is full of and a phone's keyboard hides behind two
/// taps.
const kEditorSymbols = [
  '{',
  '}',
  '(',
  ')',
  '[',
  ']',
  '/',
  '\\',
  '|',
  '<',
  '>',
  '=',
  '"',
  "'",
  '`',
  '\$',
  '&',
  '#',
  ';',
  ':',
  '-',
  '_',
  '*',
  '~',
  '!',
];

/// Undo, redo, Tab, arrows and the characters code needs, in a row over the
/// phone's keyboard. It scrolls sideways; what is used most comes first.
///
/// It counts as a part of the editor, which drops its focus, and the keyboard
/// with it, on a tap anywhere else.
class EditorKeyRow extends StatelessWidget {
  const EditorKeyRow({super.key, required this.controller});

  final re.CodeLineEditingController controller;

  static const double height = 48;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context).editor.keys;
    final colors = context.colors;
    final scheme = toolbarSchemeFromTheme(context);
    Widget key(
      String label,
      String name,
      VoidCallback onTap, {
      bool repeatable = false,
      double width = 44,
    }) => Padding(
      padding: const EdgeInsets.only(right: AppTheme.space4),
      child: SizedBox(
        width: width,
        child: ExcludeFocus(
          child: ToolbarKeyButton(
            label: label,
            semanticLabel: name,
            colorScheme: scheme,
            repeatable: repeatable,
            height: 38,
            onTap: () {
              onTap();
              controller.makeCursorVisible();
            },
          ),
        ),
      ),
    );
    VoidCallback move(AxisDirection direction) =>
        () => controller.moveCursor(direction);

    return re.CodeEditorTapRegion(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: colors.surfaceCard,
          border: Border(top: BorderSide(color: colors.surfaceBorder)),
        ),
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
            AppTheme.space8,
            AppTheme.space4,
            AppTheme.space4,
            AppTheme.space4,
          ),
          children: [
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) => Row(
                children: [
                  _Dimmed(
                    enabled: controller.canUndo,
                    child: key('↶', t.undo, controller.undo, repeatable: true),
                  ),
                  _Dimmed(
                    enabled: controller.canRedo,
                    child: key('↷', t.redo, controller.redo, repeatable: true),
                  ),
                ],
              ),
            ),
            key('TAB', t.tab, controller.applyIndent, width: 52),
            key('⇤', t.outdent, controller.applyOutdent),
            key('←', t.left, move(AxisDirection.left), repeatable: true),
            key('↑', t.up, move(AxisDirection.up), repeatable: true),
            key('↓', t.down, move(AxisDirection.down), repeatable: true),
            key('→', t.right, move(AxisDirection.right), repeatable: true),
            key(
              'HOME',
              t.lineStart,
              controller.moveCursorToLineStart,
              width: 56,
            ),
            key('END', t.lineEnd, controller.moveCursorToLineEnd, width: 52),
            for (final symbol in kEditorSymbols)
              key(
                symbol,
                symbol,
                () => controller.replaceSelection(symbol),
                repeatable: true,
              ),
          ],
        ),
      ),
    );
  }
}

/// A key with nothing to do right now.
class _Dimmed extends StatelessWidget {
  const _Dimmed({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !enabled,
    child: Opacity(opacity: enabled ? 1 : 0.4, child: child),
  );
}
