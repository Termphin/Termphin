import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:termphin/widgets/terminal/terminal_scheme_theme.dart';
import 'package:termphin/widgets/ui/app_sheet.dart';
import 'package:termphin/widgets/window/shortcuts_dialog.dart';

import '../../support/test_app.dart';

void main() {
  testWidgets('the shortcuts wear the colours of the terminal under them', (
    tester,
  ) async {
    addTearDown(() => terminalOnScreen.value = false);
    await pumpTestApp(tester, const Scaffold(body: SizedBox.shrink()));

    Future<bool> themed() async {
      unawaited(showShortcutsDialog(tester.element(find.byType(Scaffold))));
      await tester.pumpAndSettle();
      final found = find
          .ancestor(
            of: find.byType(AppDialogFrame),
            matching: find.byType(TerminalSchemeTheme),
          )
          .evaluate()
          .isNotEmpty;
      Navigator.of(tester.element(find.byType(AppDialogFrame))).pop();
      await tester.pumpAndSettle();
      return found;
    }

    expect(await themed(), isFalse);
    terminalOnScreen.value = true;
    expect(await themed(), isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
