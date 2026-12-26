import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:termphin/widgets/ui/app_dialog.dart';

import '../../support/test_app.dart';

void main() {
  Future<void> pumpDialog(
    WidgetTester tester, {
    required String confirm,
    required String cancel,
  }) async {
    tester.view.physicalSize = const Size(411, 890);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpTestApp(
      tester,
      AppDialog(
        title: 'Title',
        content: const Text('Body'),
        confirm: AppDialogButton(label: confirm, onPressed: () {}),
        cancel: AppDialogButton(label: cancel, onPressed: () {}),
      ),
    );
  }

  testWidgets('short buttons share a row, cancel first', (tester) async {
    await pumpDialog(tester, confirm: 'Save', cancel: 'Cancel');

    final confirm = tester.getRect(find.byType(FilledButton));
    final cancel = tester.getRect(find.byType(OutlinedButton));
    expect(confirm.top, cancel.top);
    expect(confirm.width, cancel.width);
    expect(cancel.right, lessThan(confirm.left));
  });

  testWidgets('a label too long for half the width stacks them', (
    tester,
  ) async {
    await pumpDialog(
      tester,
      confirm: 'Accept this and remember it',
      cancel: 'Cancel',
    );

    final confirm = tester.getRect(find.byType(FilledButton));
    final cancel = tester.getRect(find.byType(OutlinedButton));
    expect(confirm.bottom, lessThan(cancel.top));
    expect(confirm.width, cancel.width);
  });

  testWidgets('a choice answers with its value, cancel with null', (
    tester,
  ) async {
    final answers = <int?>[];
    await pumpTestApp(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => answers.add(
            await showChoiceDialog<int>(
              context,
              title: 'Which?',
              message: 'Pick one',
              choices: const [
                DialogChoice(
                  value: 1,
                  label: 'One',
                  hint: 'The first',
                  icon: PhosphorIconsRegular.copy,
                ),
                DialogChoice(
                  value: 2,
                  label: 'Two',
                  hint: 'The second',
                  icon: PhosphorIconsRegular.swap,
                  destructive: true,
                ),
              ],
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(answers, [2, null]);
  });
}
