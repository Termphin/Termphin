@TestOn('linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('appimage'));
  tearDown(() => dir.deleteSync(recursive: true));

  void script(String path, String body) {
    final file = File('${dir.path}/$path')..createSync(recursive: true);
    file.writeAsStringSync('#!/bin/sh\n$body\n');
    Process.runSync('chmod', ['755', file.path]);
  }

  /// What the app is started with when the system answers [ldd] about the
  /// libraries it needs.
  String started({required String ldd, String? already}) {
    File('linux/packaging/AppRun').copySync('${dir.path}/AppRun');
    script('usr/bin/termphin', r'echo "libs=$LD_LIBRARY_PATH args=$*"');
    script('bin/ldd', "echo '$ldd'");
    final result = Process.runSync(
      '${dir.path}/AppRun',
      ['ssh://host', 'a b'],
      environment: {
        'PATH': '${dir.path}/bin:${Platform.environment['PATH']}',
        'LD_LIBRARY_PATH': ?already,
      },
    );
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return (result.stdout as String).trim().replaceAll(
      dir.resolveSymbolicLinksSync(),
      'APPDIR',
    );
  }

  test('a system without libsecret gets the one in the AppImage', () {
    const ldd = 'libsecret-1.so.0 => not found';
    expect(
      started(ldd: ldd),
      'libs=APPDIR/usr/lib/fallback args=ssh://host a b',
    );
    expect(
      started(ldd: ldd, already: '/opt/lib'),
      'libs=/opt/lib:APPDIR/usr/lib/fallback args=ssh://host a b',
    );
  });

  test('a system with libsecret uses its own', () {
    expect(
      started(ldd: 'libsecret-1.so.0 => /usr/lib/libsecret-1.so.0 (0x1)'),
      'libs= args=ssh://host a b',
    );
  });

  test('the pictures shown in software catalogs are in the repository', () {
    final info = File(
      'linux/packaging/dev.termphin.termphin.metainfo.xml',
    ).readAsStringSync();
    final images = RegExp('<image>(.*?)</image>').allMatches(info).toList();
    expect(images, isNotEmpty);
    for (final image in images) {
      final url = image.group(1)!;
      const base = 'https://raw.githubusercontent.com/Termphin/Termphin/main/';
      expect(url, startsWith(base));
      expect(
        File(url.substring(base.length)).existsSync(),
        isTrue,
        reason: url,
      );
    }
  });
}
