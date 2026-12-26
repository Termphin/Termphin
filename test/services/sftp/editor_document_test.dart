import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/editor_document.dart';

/// Opening a file and saving it back must not change what nobody edited.
void main() {
  EditorDocument decode(String text) =>
      EditorDocument.decode(utf8.encode(text));

  for (final (name, content) in [
    ('Unix', 'a\nb\n'),
    ('Windows', 'a\r\nb\r\n'),
    ('old Mac', 'a\rb\r'),
    ('no', 'one line'),
    ('empty', ''),
    ('byte order mark and Windows', '\uFEFFa\r\nb'),
  ]) {
    test('$name line breaks come back as they were', () {
      final document = decode(content);
      expect(document.text, isNot(contains('\r')));
      expect(document.text, isNot(contains('\uFEFF')));
      expect(document.isUtf8, isTrue);
      expect(
        utf8.encode(document.restore(document.text)),
        utf8.encode(content),
      );
    });
  }

  test('a line added to a Windows file ends the Windows way', () {
    expect(decode('a\r\nb\r\n').restore('a\nnew\nb\n'), 'a\r\nnew\r\nb\r\n');
  });

  test('mixed line breaks become the kind most lines have', () {
    final document = decode('a\r\nb\r\nc\n');
    expect(document.restore(document.text), 'a\r\nb\r\nc\r\n');
    final unix = decode('a\nb\nc\r\n');
    expect(unix.restore(unix.text), 'a\nb\nc\n');
  });

  test('another encoding is told apart, and still shown', () {
    final document = EditorDocument.decode(
      Uint8List.fromList([...ascii.encode('caf'), 0xE9]),
    );
    expect(document.isUtf8, isFalse);
    expect(document.text, startsWith('caf'));
  });
}
