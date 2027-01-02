import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Xcode refuses to open a project in which two things share an ID, and
/// nothing but a build on a Mac would say so.
void main() {
  for (final platform in ['ios', 'macos']) {
    test('the $platform project gives everything an ID of its own', () {
      final project = File(
        '$platform/Runner.xcodeproj/project.pbxproj',
      ).readAsStringSync();
      final ids = [
        for (final match in RegExp(
          r'^\t\t(\w{24}) (?:/\*.*?\*/ )?= \{',
          multiLine: true,
        ).allMatches(project))
          match[1]!,
      ];
      expect(ids, isNotEmpty);
      final seen = <String>{};
      expect([
        for (final id in ids)
          if (!seen.add(id)) id,
      ], isEmpty);
    });
  }
}
