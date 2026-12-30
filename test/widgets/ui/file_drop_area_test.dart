import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:termphin/widgets/ui/file_drop_area.dart';

import '../../support/test_app.dart';

/// Tells every enabled target, hidden ones included, as the plugin does.
void _tellAll(
  WidgetTester tester,
  void Function(DropTarget target, DropEventDetails details) tell,
  Offset at,
) {
  final details = DropEventDetails(localPosition: at, globalPosition: at);
  final targets = tester.widgetList<DropTarget>(
    find.byType(DropTarget, skipOffstage: false),
  );
  for (final target in targets) {
    if (target.enable) tell(target, details);
  }
}

Future<void> _dropAt(WidgetTester tester, Offset at) async {
  _tellAll(tester, (target, details) {
    target.onDragDone!(
      DropDoneDetails(
        files: [DropItemFile('/tmp/a.txt')],
        localPosition: at,
        globalPosition: at,
      ),
    );
  }, at);
  await tester.pump();
}

void main() {
  late List<String> drops;

  setUp(() => drops = []);

  Widget area(String name, {Widget? child}) => FileDropArea(
    label: name,
    highlightKey: ValueKey('highlight-$name'),
    onDrop: (files) => drops.add('$name:${files.single.path}'),
    child: child ?? const SizedBox.expand(),
  );

  testWidgets('files go to the session in front, not to the ones kept behind', (
    tester,
  ) async {
    await pumpTestApp(
      tester,
      Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: Offstage(child: area('hidden'))),
            Positioned.fill(child: area('front')),
            Positioned.fill(child: Offstage(child: area('hidden too'))),
          ],
        ),
      ),
    );
    await _dropAt(tester, const Offset(300, 300));
    expect(drops, ['front:/tmp/a.txt']);
  });

  testWidgets('side by side, the one under the pointer takes them', (
    tester,
  ) async {
    await pumpTestApp(
      tester,
      Scaffold(
        body: Row(
          children: [
            Expanded(child: area('left')),
            Expanded(child: area('right')),
          ],
        ),
      ),
    );
    await _dropAt(tester, tester.getCenter(find.byType(FileDropArea).last));
    expect(drops, ['right:/tmp/a.txt']);
  });

  testWidgets('under a dialog nothing is taken', (tester) async {
    await pumpTestApp(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => area(
            'behind',
            child: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const AlertDialog(title: Text('Asking')),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await _dropAt(tester, const Offset(300, 300));
    expect(drops, isEmpty);
  });

  testWidgets('marks itself while files hover, and only when in front', (
    tester,
  ) async {
    await pumpTestApp(
      tester,
      Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: Offstage(child: area('hidden'))),
            Positioned.fill(child: area('front')),
          ],
        ),
      ),
    );
    _tellAll(
      tester,
      (target, details) => target.onDragEntered!(details),
      const Offset(300, 300),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('highlight-front')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('highlight-hidden'), skipOffstage: false),
      findsNothing,
    );
    _tellAll(
      tester,
      (target, details) => target.onDragExited!(details),
      const Offset(300, 300),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('highlight-front')), findsNothing);
  });
}
