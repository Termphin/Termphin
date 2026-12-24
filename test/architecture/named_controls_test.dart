import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A button that is only an icon says nothing to a screen reader, and nothing
/// to a mouse resting on it, unless it carries a tooltip.
void main() {
  test('every icon button has a tooltip', () {
    final button = RegExp(r'\b(?:Bar)?IconButton(?:\.\w+)?\(');
    final unnamed = <String>[];
    for (final root in ['lib/screens', 'lib/widgets']) {
      for (final file in Directory(root).listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        final source = file.readAsStringSync();
        for (final match in button.allMatches(source)) {
          if (match[0]!.contains('styleFrom')) continue;
          var end = match.end;
          for (var depth = 1; depth > 0; end++) {
            if (source[end] == '(') depth++;
            if (source[end] == ')') depth--;
          }
          if (source.substring(match.start, end).contains('tooltip')) continue;
          final line = '\n'.allMatches(source.substring(0, match.start)).length;
          unnamed.add('${file.path}:${line + 1}');
        }
      }
    }
    expect(unnamed, isEmpty);
  });
}
