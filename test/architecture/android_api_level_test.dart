import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Calls that came with a minor Android release, which `SDK_INT` cannot tell
/// apart: on Android 16.0 one of them ends the whole app, and every transfer
/// did.
void main() {
  test('what Android 16.1 added is asked for only there', () {
    const added = ['setRequestPromotedOngoing('];
    const guard = 'SDK_INT_FULL >= Build.VERSION_CODES_FULL.BAKLAVA_1';
    final unguarded = <String>[];
    for (final file in Directory(
      'android/app/src/main/kotlin',
    ).listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.kt')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!added.any(lines[i].contains)) continue;
        if (i > 0 && lines[i - 1].contains(guard)) continue;
        unguarded.add('${file.path}:${i + 1}');
      }
    }
    expect(unguarded, isEmpty);
  });
}
