import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/app/release_notes_service.dart';
import 'package:termphin/services/app/version_compare.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an Unreleased entry is not in the history', () async {
    final versions = (await ReleaseNotesService.instance.allEntries())
        .map((e) => e.version)
        .toList();

    expect(versions, isNot(contains('Unreleased')));
    for (final version in versions) {
      expect(isReleasedVersion(version), isTrue, reason: version);
    }
  });

  test('the bundled asset parses into ordered, non-empty categories', () async {
    final entries = await ReleaseNotesService.instance.allEntries();

    expect(entries, isNotEmpty);
    for (final entry in entries) {
      expect(entry.version, isNotEmpty);
      expect(entry.date, isNotEmpty);
      for (final category in entry.categories) {
        expect(category.items, isNotEmpty);
      }
    }
  });

  test('allEntries is sorted newest first', () async {
    final versions = (await ReleaseNotesService.instance.allEntries())
        .map((e) => e.version)
        .toList();

    final descending = [...versions]
      ..sort((a, b) {
        int compare(String x, String y) {
          final xs = x.split('.').map(int.parse).toList();
          final ys = y.split('.').map(int.parse).toList();
          for (var i = 0; i < xs.length || i < ys.length; i++) {
            final xv = i < xs.length ? xs[i] : 0;
            final yv = i < ys.length ? ys[i] : 0;
            if (xv != yv) return xv.compareTo(yv);
          }
          return 0;
        }

        return compare(b, a);
      });
    expect(versions, descending);
  });
}
