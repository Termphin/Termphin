import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/local_names.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('an ordinary name is left as it is', () {
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      for (final name in [
        'report.txt',
        '.bashrc',
        'a b (1).tar.gz',
        'zażółć',
      ]) {
        expect(safeLocalName(name), name, reason: '$platform');
      }
    }
  });

  test('no name leaves the folder it is saved in', () {
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      for (final name in [
        '../../.ssh/authorized_keys',
        '/etc/passwd',
        'a/../../b',
        '..',
        '.',
        '',
        ' .. ',
        'nul\u0000byte',
      ]) {
        final safe = safeLocalName(name);
        expect(safe, isNot(anyOf('', '.', '..')), reason: '$platform $name');
        expect(safe, isNot(contains('/')), reason: '$platform $name');
        expect(safe, isNot(contains('\u0000')), reason: '$platform $name');
      }
    }
  });

  test('a backslash is a separator on Windows and a letter elsewhere', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(safeLocalName(r'..\..\Startup\x.bat'), '.._.._Startup_x.bat');
    expect(safeLocalName('notes.txt:hidden'), 'notes.txt_hidden');
    expect(safeLocalName('.. .'), '_');
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect(safeLocalName(r'a\b'), r'a\b');
    expect(safeLocalName('12:30.log'), '12:30.log');
  });

  test('only a plain name is an entry of the folder listed', () {
    for (final name in ['', '.', '..', '../x', 'a/b', '/etc', 'a\u0000b']) {
      expect(isEntryName(name), isFalse, reason: name);
    }
    for (final name in ['a', '.hidden', '...', r'a\b']) {
      expect(isEntryName(name), isTrue, reason: name);
    }
  });
}
