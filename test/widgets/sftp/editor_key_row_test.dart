import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart' as re;
import 'package:termphin/widgets/sftp/editor_key_row.dart';

import '../../support/test_app.dart';

void main() {
  late re.CodeLineEditingController text;

  Future<void> pump(WidgetTester tester, String content) async {
    text = re.CodeLineEditingController.fromText(content);
    addTearDown(text.dispose);
    await pumpTestApp(
      tester,
      Scaffold(
        body: Column(
          children: [
            const Spacer(),
            EditorKeyRow(controller: text),
          ],
        ),
      ),
      size: const Size(2400, 400),
    );
  }

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('types what a phone keyboard hides', (tester) async {
    await pump(tester, '');
    for (final key in ['{', '/', r'\', r'$', '}']) {
      await press(tester, key);
    }

    expect(text.text, r'{/\$}');
  });

  testWidgets('a symbol takes the place of what is selected', (tester) async {
    await pump(tester, 'one');
    text.selectAll();
    await press(tester, '#');

    expect(text.text, '#');
  });

  testWidgets('Tab moves the line in and out', (tester) async {
    await pump(tester, 'run');
    await press(tester, 'TAB');
    expect(text.text, '  run');
    await press(tester, '⇤');
    expect(text.text, 'run');
  });

  testWidgets('undo takes a change back and redo puts it there', (
    tester,
  ) async {
    await pump(tester, 'a');
    await press(tester, 'END');
    await press(tester, ';');
    expect(text.text, 'a;');
    await press(tester, '↶');
    expect(text.text, 'a');
    await press(tester, '↷');
    expect(text.text, 'a;');
  });

  testWidgets('undo does nothing while there is nothing to undo', (
    tester,
  ) async {
    await pump(tester, 'a');
    await tester.tap(find.text('↶'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));

    expect(text.text, 'a');
  });

  testWidgets('the arrows move the caret', (tester) async {
    await pump(tester, 'one\ntwo');
    await press(tester, '↓');
    await press(tester, 'END');
    expect(text.selection.extentIndex, 1);
    expect(text.selection.extentOffset, 3);
    await press(tester, '←');
    await press(tester, '↑');
    expect(text.selection.extentIndex, 0);
    expect(text.selection.extentOffset, 2);
    await press(tester, 'HOME');
    expect(text.selection.extentOffset, 0);
  });
}
