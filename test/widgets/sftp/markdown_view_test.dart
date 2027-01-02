import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:termphin/widgets/sftp/markdown_view.dart';

import '../../support/test_app.dart';

void main() {
  Future<void> show(WidgetTester tester, String text, {Size? size}) async {
    await pumpTestApp(
      tester,
      Scaffold(body: MarkdownView(text: text)),
      size: size,
    );
    await tester.pumpAndSettle();
  }

  String shown(WidgetTester tester) => [
    for (final text in tester.widgetList<RichText>(find.byType(RichText)))
      text.text.toPlainText(),
  ].join('\n');

  /// Every run of text on screen with what tapping it would do.
  Map<String, GestureRecognizer?> taps(WidgetTester tester) {
    final found = <String, GestureRecognizer?>{};
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      text.text.visitChildren((span) {
        if (span case TextSpan(:final text?, :final recognizer)) {
          found[text] = recognizer;
        }
        return true;
      });
    }
    return found;
  }

  testWidgets('shows what the marks mean, not the marks', (tester) async {
    await show(tester, '''
---
title: hidden
---
# Setup

Some **bold** and `code`.

- one
- two

1. first

- [x] done
- [ ] open

> quoted

```sh
make <all> & go
```

| Port | Use |
|------|-----|
| 22   | SSH |
''');
    final text = shown(tester);

    for (final part in [
      'Setup',
      'Some bold and code.',
      'one',
      'first',
      'done',
      'quoted',
      'make <all> & go',
      'Port',
      '22',
    ]) {
      expect(text, contains(part));
    }
    for (final mark in ['# ', '**', '`', '[x]', '|--', 'title: hidden']) {
      expect(text, isNot(contains(mark)));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('only addresses of the web can be tapped', (tester) async {
    await show(
      tester,
      '[web](https://example.com) [file](../other.md) '
      '[script](javascript:alert(1)) [local](file:///etc/passwd) [here](#top)',
    );
    final found = taps(tester);

    expect(found['web'], isNotNull);
    for (final name in ['file', 'script', 'local', 'here']) {
      expect(found.containsKey(name), isTrue, reason: name);
      expect(found[name], isNull, reason: name);
    }
  });

  testWidgets('an image is its description, and is not fetched', (
    tester,
  ) async {
    await show(tester, '![The dashboard](https://example.com/track.png)');

    expect(shown(tester), contains('The dashboard'));
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('a wide table and long code fit a narrow phone', (tester) async {
    await show(
      tester,
      '| ${List.filled(8, 'a long heading').join(' | ')} |\n'
      '|${'---|' * 8}\n'
      '| ${List.filled(8, 'value').join(' | ')} |\n\n'
      '```\n${'x' * 400}\n```\n\n'
      '${List.generate(6, (i) => '${'  ' * i}- level $i').join('\n')}\n',
      size: const Size(320, 1400),
    );

    expect(tester.takeException(), isNull);
    expect(shown(tester), contains('level 5'));
  });

  testWidgets('odd input is shown, never thrown over', (tester) async {
    for (final text in [
      '',
      '---',
      '<script>alert(1)</script>',
      '| a |\n|--|',
      '- ',
      '[](',
      '![',
      '# ' * 50,
      '> ' * 40,
    ]) {
      await show(tester, text);
      expect(tester.takeException(), isNull, reason: text);
    }
  });
}
