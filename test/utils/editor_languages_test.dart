import 'package:flutter_test/flutter_test.dart';

import 'package:termphin/utils/editor_languages.dart';

void main() {
  test('common extensions map to a language id', () {
    final dart = editorLanguageForFile('a.dart');
    expect(dart, isNotNull);
    expect(dart!.id, 'dart');

    expect(editorLanguageForFile('a.py')!.id, 'python');
    expect(editorLanguageForFile('a.rs')!.id, 'rust');
    expect(editorLanguageForFile('a.ts')!.id, 'typescript');
    expect(editorLanguageForFile('a.go')!.id, 'go');
  });

  test('aliases collapse to their parent language', () {
    expect(editorLanguageForFile('a.yml')!.id, 'yaml');
    expect(editorLanguageForFile('a.jsx')!.id, 'javascript');
    expect(editorLanguageForFile('a.tsx')!.id, 'typescript');
    expect(editorLanguageForFile('a.svg')!.id, 'xml');
    expect(editorLanguageForFile('a.htm')!.id, 'xml');
    expect(editorLanguageForFile('a.zsh')!.id, 'bash');
    expect(editorLanguageForFile('a.toml')!.id, 'ini');
    expect(editorLanguageForFile('a.patch')!.id, 'diff');
  });

  test('case-insensitive lookup', () {
    expect(editorLanguageForFile('a.DART')!.id, 'dart');
    expect(editorLanguageForFile('a.Py')!.id, 'python');
  });

  test('unknown extensions return null', () {
    expect(editorLanguageForFile('a.'), isNull);
    expect(editorLanguageForFile('a.xyzzy'), isNull);
    expect(editorLanguageForFile('a.bin'), isNull);
  });

  test('every entry carries a highlight mode', () {
    for (final ext in [
      'dart',
      'json',
      'yaml',
      'xml',
      'md',
      'js',
      'ts',
      'py',
      'java',
      'kt',
      'c',
      'cpp',
      'cs',
      'go',
      'rs',
      'rb',
      'php',
      'sh',
      'sql',
      'css',
      'swift',
      'ini',
      'lua',
      'mk',
      'dockerfile',
      'ps1',
      'm',
      'diff',
    ]) {
      final entry = editorLanguageForFile('a.$ext');
      expect(entry, isNotNull, reason: ext);
      expect(entry!.mode.mode, isNotNull, reason: ext);
    }
  });
}
