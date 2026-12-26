import 'dart:convert';
import 'dart:typed_data';

/// A text file as the editor holds it, and what it takes to write it back
/// the way it was.
///
/// The editor knows only `\n` between lines, so [text] has nothing else;
/// [restore] puts the file's own line breaks and byte order mark back. A file
/// that mixes line breaks gets the kind most of its lines have.
class EditorDocument {
  const EditorDocument._(
    this.text,
    this._lineBreak,
    this._hasMark,
    this.isUtf8,
  );

  factory EditorDocument.decode(Uint8List bytes) {
    final hasMark =
        bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF;
    String content;
    var isUtf8 = true;
    try {
      content = utf8.decode(bytes);
    } on FormatException {
      content = utf8.decode(bytes, allowMalformed: true);
      isUtf8 = false;
    }
    if (!content.contains('\r')) {
      return EditorDocument._(content, '\n', hasMark, isUtf8);
    }
    final crlf = '\r\n'.allMatches(content).length;
    final cr = '\r'.allMatches(content).length - crlf;
    final lf = '\n'.allMatches(content).length - crlf;
    final lineBreak = crlf >= lf && crlf >= cr
        ? '\r\n'
        : lf >= cr
        ? '\n'
        : '\r';
    final text = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    return EditorDocument._(text, lineBreak, hasMark, isUtf8);
  }

  final String text;
  final String _lineBreak;
  final bool _hasMark;

  /// False for a file in another encoding, or no text at all. What could not
  /// be read is already lost from [text], so it must never be saved.
  final bool isUtf8;

  /// [edited] as the file should have it.
  String restore(String edited) {
    final lines = _lineBreak == '\n'
        ? edited
        : edited.replaceAll('\n', _lineBreak);
    return _hasMark ? '\uFEFF$lines' : lines;
  }
}
