import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/widgets/terminal/special_keys_toolbar.dart';

import 'support/test_app.dart';

void main() {
  test('normalizes unsupported and duplicate toolbar actions', () {
    final normalized = normalizeToolbarOrder([
      'esc',
      'unsupported_action',
      'esc',
      'tab',
    ]);

    expect(normalized, hasLength(kToolbarSlotCount));
    expect(normalized.where((id) => id == 'esc'), hasLength(1));
    expect(normalized, isNot(contains('unsupported_action')));
    expect(normalized, contains('tab'));
  });

  testWidgets('follows layout edits made while it stays mounted', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final ctrlNotifier = ValueNotifier(CtrlMode.off);
    addTearDown(ctrlNotifier.dispose);
    final altNotifier = ValueNotifier(AltMode.off);
    addTearDown(altNotifier.dispose);

    await pumpTestApp(
      tester,
      Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SpecialKeysToolbar(
            onKey: (_) {},
            ctrlNotifier: ctrlNotifier,
            altNotifier: altNotifier,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ESC'), findsOneWidget);

    await saveToolbarLayout(
      ToolbarLayout(
        order: ['ctrl_c', ...List.filled(kToolbarSlotCount - 1, '')],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ctrl+C'), findsOneWidget);
    expect(find.text('ESC'), findsNothing);
  });

  testWidgets('shift changes what tab sends and clears after one key', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final ctrlNotifier = ValueNotifier(CtrlMode.off);
    addTearDown(ctrlNotifier.dispose);
    final altNotifier = ValueNotifier(AltMode.off);
    addTearDown(altNotifier.dispose);
    final shiftNotifier = ValueNotifier(ShiftMode.off);
    addTearDown(shiftNotifier.dispose);
    final sent = <List<int>>[];

    await saveToolbarLayout(
      ToolbarLayout(
        order: ['shift', 'tab', ...List.filled(kToolbarSlotCount - 2, '')],
      ),
    );

    await pumpTestApp(
      tester,
      Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SpecialKeysToolbar(
            onKey: (data) => sent.add(data.toList()),
            ctrlNotifier: ctrlNotifier,
            altNotifier: altNotifier,
            shiftNotifier: shiftNotifier,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('SHIFT'));
    await tester.pump();
    expect(shiftNotifier.value, ShiftMode.oneshot);

    await tester.tap(find.text('TAB'));
    await tester.pump();
    expect(sent, [
      [0x1b, 0x5b, 0x5a],
    ]);
    expect(shiftNotifier.value, ShiftMode.off);

    await tester.tap(find.text('TAB'));
    await tester.pump();
    expect(sent.last, [0x09]);
  });

  testWidgets('symbol keys send their character', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final ctrlNotifier = ValueNotifier(CtrlMode.off);
    addTearDown(ctrlNotifier.dispose);
    final altNotifier = ValueNotifier(AltMode.off);
    addTearDown(altNotifier.dispose);
    final sent = <List<int>>[];

    await saveToolbarLayout(
      ToolbarLayout(
        order: ['sym_pipe', ...List.filled(kToolbarSlotCount - 1, '')],
      ),
    );

    await pumpTestApp(
      tester,
      Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SpecialKeysToolbar(
            onKey: (data) => sent.add(data.toList()),
            ctrlNotifier: ctrlNotifier,
            altNotifier: altNotifier,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('|'));
    await tester.pump();

    expect(sent, [
      [0x7c],
    ]);
  });

  testWidgets('one row at a time keeps every key, a page further', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final ctrlNotifier = ValueNotifier(CtrlMode.off);
    addTearDown(ctrlNotifier.dispose);
    final altNotifier = ValueNotifier(AltMode.off);
    addTearDown(altNotifier.dispose);
    await saveToolbarLayout(
      ToolbarLayout(
        order: [
          for (var i = 0; i < kToolbarSlotCount; i++)
            switch (i) {
              0 => 'ctrl_c',
              kToolbarColumns => 'tab',
              _ => '',
            },
        ],
      ),
    );

    Future<double> heightWith({required bool oneRow}) async {
      await pumpTestApp(
        tester,
        Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SpecialKeysToolbar(
              onKey: (_) {},
              ctrlNotifier: ctrlNotifier,
              altNotifier: altNotifier,
              oneRow: oneRow,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getSize(find.byType(SpecialKeysToolbar)).height;
    }

    final full = await heightWith(oneRow: false);
    expect(find.text('TAB'), findsOneWidget);

    expect(await heightWith(oneRow: true), lessThan(full - 25));
    expect(find.text('Ctrl+C'), findsOneWidget);
    expect(find.text('TAB'), findsNothing);
    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('TAB'), findsOneWidget);
  });
}
