import 'dart:math';

import 'package:terminal_view/core.dart';

/// Turns raw terminal output into plain text fit for a read-only view.
///
/// Escape sequences are dropped rather than interpreted: a snippet run's
/// output is read, not driven, so colour, cursor moves and window-title
/// chatter are noise. Carriage returns and backspaces *are* honoured, because
/// progress output leans on them and ignoring them leaves a line of overwritten
/// garbage rather than the one value the command meant to show.
///
/// Of the control characters, only the two that carry layout are kept; the
/// rest (BEL, and anything else that slipped through) would only render as
/// tofu.
String stripAnsi(String input) {
  final out = StringBuffer();
  var index = 0;
  while (index < input.length) {
    final code = input.codeUnitAt(index);
    if (code == 0x1b) {
      index = _skipEscape(input, index);
      continue;
    }
    index++;
    if (code == 0x0a || code == 0x09 || code == 0x0d || code == 0x08) {
      out.writeCharCode(code);
    } else if (code >= 0x20 || code == 0x0b || code == 0x0c) {
      out.writeCharCode(code);
    }
  }
  return _applyOverwrites(out.toString());
}

/// Returns the index just past the escape sequence starting at [start].
///
/// A sequence cut short by the end of the buffer swallows the remainder: it
/// is the tail of a chunk that has not fully arrived, and printing its
/// fragments would put junk on screen for one frame.
///
/// A CSI sequence (`[`) ends at its final byte; a string sequence (`]`, `P`,
/// `X`, `^`, `_`) runs until BEL or ST (`ESC \`).
int _skipEscape(String input, int start) {
  final next = start + 1;
  if (next >= input.length) return input.length;
  switch (input[next]) {
    case '[':
      var index = next + 1;
      while (index < input.length) {
        final code = input.codeUnitAt(index);
        index++;
        if (code >= 0x40 && code <= 0x7e) return index;
      }
      return input.length;
    case ']':
    case 'P':
    case 'X':
    case '^':
    case '_':
      var index = next + 1;
      while (index < input.length) {
        final code = input.codeUnitAt(index);
        if (code == 0x07) return index + 1;
        if (code == 0x1b) {
          return index + 1 < input.length && input[index + 1] == '\\'
              ? index + 2
              : index + 1;
        }
        index++;
      }
      return input.length;
    default:
      return next + 1;
  }
}

/// Replays carriage returns and backspaces per line, so `\rDone` reads as
/// `Done` rather than as whatever it was painted over.
String _applyOverwrites(String text) {
  return text
      .split('\n')
      .map((line) {
        final buffer = <int>[];
        var column = 0;
        for (final code in line.codeUnits) {
          if (code == 0x0d) {
            column = 0;
          } else if (code == 0x08) {
            if (column > 0) column--;
          } else if (column < buffer.length) {
            buffer[column] = code;
            column++;
          } else {
            buffer.add(code);
            column++;
          }
        }
        return String.fromCharCodes(buffer);
      })
      .join('\n');
}

/// What a paste sends to the shell.
///
/// A shell that turned on bracketed paste gets the text wrapped, so it inserts
/// it rather than running each line as it arrives. Escape characters are
/// dropped from inside first: a pasted `ESC [201~` would close the bracket
/// early and run whatever follows it - text the server itself can put on the
/// clipboard with OSC 52. A shell that never asked gets the text as typed;
/// there is nothing to wrap it in that it would understand.
///
/// Either way a line break goes out as what Enter sends, a carriage return.
/// PowerShell takes a line feed for Ctrl+Enter, which opens a line above, and
/// ran the pasted lines from the last to the first.
String pastePayload(String text, {required bool bracketed}) {
  final typed = text.replaceAll(RegExp(r'\r?\n'), '\r');
  if (!bracketed) return typed;
  final inside = typed.replaceAll(RegExp('[\x1b\x9b]'), '');
  return '\x1b[200~$inside\x1b[201~';
}

final _urlPattern = RegExp(r'https?://[^\s]+');
final _urlTrailingPunctuation = RegExp(r'[.,;:!?)\]>]+$');

/// Where the web addresses in [text] start and end (exclusive), trailing
/// punctuation left off. Only http and https - a scheme the server chose
/// (`javascript:`, `file:`, `intent:`) is text, never a link.
List<(int, int)> _spans(String text) {
  if (!text.contains('http')) return const [];
  return [
    for (final match in _urlPattern.allMatches(text))
      (match.start, match.start + _urlLength(match.group(0)!)),
  ];
}

/// How much of [run] is the address: without the punctuation of the sentence
/// around it, but with a closing bracket that has its opening one inside, as
/// in `/wiki/Rust_(programming_language)`.
int _urlLength(String run) {
  var end = run.replaceFirst(_urlTrailingPunctuation, '').length;
  while (end < run.length) {
    final open = switch (run[end]) {
      ')' => '(',
      ']' => '[',
      _ => null,
    };
    if (open == null) break;
    final inside = run.substring(0, end);
    if (open.allMatches(inside).length <= run[end].allMatches(inside).length) {
      break;
    }
    end++;
  }
  return end;
}

/// One row's part of a logical line, and the column its text starts at.
typedef LineSlice = ({int column, String text});

/// How far short of the right edge a full-screen program may stop a row it
/// broke itself: its own padding, a border, a scrollbar.
const _softWrapMargin = 10;

final _urlRun = RegExp(r"^[A-Za-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]+$");

/// Blank space and box drawing: what a full-screen program pads a row with.
bool _isPadding(int code) =>
    code <= 0x20 || code == 0xa0 || (code >= 0x2500 && code <= 0x257f);

int _contentStart(String row) {
  var index = 0;
  while (index < row.length && _isPadding(row.codeUnitAt(index))) {
    index++;
  }
  return index;
}

int _contentEnd(String row) {
  var index = row.length;
  while (index > 0 && _isPadding(row.codeUnitAt(index - 1))) {
    index--;
  }
  return index;
}

/// Whether row [next] carries on the line in row [prev].
///
/// The terminal says so for its own wrap ([wrapped]). A full-screen program
/// breaks a long address itself and pads both rows, so that is read off the
/// text: [prev] ends in an address, or the middle of one, close to the right
/// edge, and [next] goes straight on with more of it. Not when the terminal
/// wrapped onto [prev] ([prevWrapped]): such a program never writes past the
/// edge, so that row ends where a newline was printed.
bool continuesLine(
  String prev,
  String next, {
  required bool wrapped,
  required bool prevWrapped,
  required int width,
}) {
  if (wrapped) return true;
  if (prevWrapped) return false;
  final end = _contentEnd(prev);
  if (end == 0 || end < width - _softWrapMargin) return false;
  var tokenStart = end;
  while (tokenStart > 0 && !_isPadding(prev.codeUnitAt(tokenStart - 1))) {
    tokenStart--;
  }
  final token = prev.substring(tokenStart, end);
  if (!_urlRun.hasMatch(token)) return false;
  if (!token.contains('://') && tokenStart != _contentStart(prev)) return false;

  final start = _contentStart(next);
  var tokenEnd = start;
  while (tokenEnd < next.length && !_isPadding(next.codeUnitAt(tokenEnd))) {
    tokenEnd++;
  }
  final carried = next.substring(start, tokenEnd);
  return _urlRun.hasMatch(carried) && !carried.startsWith('http');
}

/// The slices of [rows] that make one logical line, given which rows the
/// terminal [wrapped]. Where a program broke the line itself, the padding
/// either side of the break is left out.
List<LineSlice> lineSlices(List<String> rows, List<bool> wrapped) {
  return [
    for (var i = 0; i < rows.length; i++)
      () {
        final start = i > 0 && !wrapped[i] ? _contentStart(rows[i]) : 0;
        final end = i + 1 < rows.length && !wrapped[i + 1]
            ? _contentEnd(rows[i])
            : rows[i].length;
        return (column: start, text: rows[i].substring(start, end));
      }(),
  ];
}

/// The web addresses in [line], as spans in each row's own columns. The
/// slices are read joined, so an address broken across rows is still one
/// link.
List<List<(int, int)>> linkSpans(List<LineSlice> line) {
  final spans = _spans(line.map((slice) => slice.text).join());
  final result = <List<(int, int)>>[];
  var sliceStart = 0;
  for (final slice in line) {
    final sliceEnd = sliceStart + slice.text.length;
    final shift = slice.column - sliceStart;
    result.add([
      for (final (start, end) in spans)
        if (start < sliceEnd && end > sliceStart)
          (max(start, sliceStart) + shift, min(end, sliceEnd) + shift),
    ]);
    sliceStart = sliceEnd;
  }
  return result;
}

/// The web address covering [column] of [row] in [line], if there is one.
///
/// Searched across the whole line, not the word under the tap: the
/// terminal's word boundaries break on `:`, `/` and `.`, so the word under a
/// finger inside a URL is never the URL.
String? linkAt(List<LineSlice> line, int row, int column) {
  final slice = line[row];
  if (column < slice.column) return null;
  final text = line.map((slice) => slice.text).join();
  final offset =
      line.take(row).fold(0, (sum, slice) => sum + slice.text.length) +
      column -
      slice.column;
  for (final (start, end) in _spans(text)) {
    if (offset >= start && offset < end) return text.substring(start, end);
  }
  return null;
}

final _terminalReport = RegExp(
  r'^\x1b(\[(M|<|I$|O$|\d+;\d+R$|[?>][\d;]*c$)|P|\])',
);

/// Whether [bytes] the terminal hands on are the user's own keys, rather than
/// the terminal answering the program: a mouse or focus report, or a reply to
/// a query (cursor position, device attributes, a DCS or OSC string). A tap
/// in a program that tracks the mouse sends a report, and that is not typing.
bool isTypedInput(List<int> bytes) {
  if (bytes.isEmpty) return false;
  if (bytes[0] != 0x1b || bytes.length == 1) return true;
  return !_terminalReport.hasMatch(String.fromCharCodes(bytes));
}

/// Everything [buffer] holds, scrollback included, as plain text - what "Copy
/// all" and "Save output" hand over. Soft-wrapped rows join back into the line
/// they came from, and the empty rows below the last output are dropped, so a
/// short session does not come back padded with a screenful of blank lines.
String terminalBufferText(Buffer buffer) => buffer.getText().trimRight();

/// One buffer row of a selection: its text (trailing blanks dropped), the
/// column that text starts at, and whether the terminal wrapped onto it.
typedef SelectedRow = ({String text, int column, bool wrapped});

/// How far short of the right edge a program that wraps its own text (Claude
/// Code, Codex, any Ink or ratatui app) may end a row: its right padding.
const _reflowMargin = 2;

/// The marks a coding agent puts before a message, which are not part of it.
const _agentMarks = {'●', '⏺'};

/// How a line of code or config ends, and never a wrapped sentence: an
/// indented row of a program's source that happens to reach the edge is
/// not a paragraph, and joining it to the next would break it.
const _codeEnds = {';', '{', '}', '(', '[', '=', '\\', '|', '&'};

/// How a line of code or config starts, and never the rest of a sentence.
const _codeStarts = {'}', ')', ']', '#', '\$', '<', '@'};

final _listMarker = RegExp(r'^([-*+•]|\d{1,3}[.)])\s+');

bool _hasBoxDrawing(String text) {
  for (final code in text.codeUnits) {
    if (code >= 0x2500 && code <= 0x257f) return true;
  }
  return false;
}

int _leadingSpaces(String text) {
  var index = 0;
  while (index < text.length && text.codeUnitAt(index) == 0x20) {
    index++;
  }
  return index;
}

/// A selection as text worth pasting somewhere else.
///
/// Rows the terminal wrapped join as they always did. On top of that, a
/// program that wraps its own text - a coding agent's answer, a man page -
/// prints each row with a newline and indents the rest of a paragraph under
/// its first word, so copied as is it comes out as a column of fragments.
/// A row continues the one above when that one ran up to the right edge:
/// the first word below would not have fitted after it within [width]. Only
/// for indented text (a shell's own output starts at the edge and is left
/// alone), only at the same indent - or any indent left of where a selection
/// started mid-row, whose own indent is out of sight - never onto a list
/// item, and never across a box drawn around a table. Then the agent's mark before a message goes,
/// and the indent every line shares.
String selectionText(List<SelectedRow> rows, {required int width}) {
  final lines = <({String text, int column, int end, bool single})>[];
  for (final row in rows) {
    if (row.wrapped && lines.isNotEmpty) {
      final last = lines.removeLast();
      lines.add((
        text: last.text + row.text,
        column: last.column,
        end: row.column + row.text.length,
        single: false,
      ));
    } else {
      lines.add((
        text: row.text,
        column: row.column,
        end: row.column + row.text.length,
        single: true,
      ));
    }
  }

  final merged = <({String text, int column, int end, bool single})>[];
  for (final line in lines) {
    if (merged.isNotEmpty && _continuesParagraph(merged.last, line, width)) {
      final last = merged.removeLast();
      merged.add((
        text: '${last.text} ${line.text.trimLeft()}',
        column: last.column,
        end: line.end,
        single: true,
      ));
    } else {
      merged.add(line);
    }
  }

  final texts = [
    for (final line in merged)
      () {
        final spaces = _leadingSpaces(line.text);
        final rest = line.text.substring(spaces);
        for (final mark in _agentMarks) {
          if (rest.startsWith('$mark ')) {
            return '${' ' * (spaces + mark.length + 1)}${rest.substring(mark.length + 1)}';
          }
        }
        return line.text;
      }(),
  ];
  int indentOf(int i) => merged[i].column + _leadingSpaces(texts[i]);
  var common = -1;
  for (var i = 0; i < texts.length; i++) {
    if (texts[i].trim().isEmpty) continue;
    final indent = indentOf(i);
    if (common < 0 || indent < common) common = indent;
  }
  if (common < 0) common = 0;
  return [
    for (var i = 0; i < texts.length; i++)
      () {
        final text = texts[i].trimRight();
        final drop = min(
          max(0, common - merged[i].column),
          _leadingSpaces(text),
        );
        return text.substring(drop);
      }(),
  ].join('\n');
}

/// Whether [next] goes on with the paragraph [prev] ends with.
bool _continuesParagraph(
  ({String text, int column, int end, bool single}) prev,
  ({String text, int column, int end, bool single}) next,
  int width,
) {
  if (!prev.single || !next.single) return false;
  if (prev.text.trim().isEmpty || next.text.trim().isEmpty) return false;
  if (_hasBoxDrawing(prev.text) || _hasBoxDrawing(next.text)) return false;

  final nextSpaces = _leadingSpaces(next.text);
  final nextBody = next.text.substring(nextSpaces);
  if (_listMarker.hasMatch(nextBody)) return false;
  if (_agentMarks.any((mark) => nextBody.startsWith('$mark '))) return false;

  final prevSpaces = _leadingSpaces(prev.text);
  final prevBody = prev.text.substring(prevSpaces);
  var bodyIndent = prev.column + prevSpaces;
  final marker =
      _listMarker.firstMatch(prevBody)?.group(0) ??
      _agentMarks
          .map((mark) => '$mark ')
          .where(prevBody.startsWith)
          .firstOrNull;
  if (marker != null) bodyIndent += marker.length;
  final nextIndent = next.column + nextSpaces;
  if (prev.column > 0 && nextIndent >= 1 && nextIndent <= prev.column) {
    bodyIndent = nextIndent;
  }
  if (bodyIndent < 1 || nextIndent != bodyIndent) return false;

  final prevText = prev.text.trimRight();
  if (_codeEnds.contains(prevText[prevText.length - 1])) return false;
  if (_codeStarts.contains(nextBody[0])) return false;

  final firstWord = nextBody.split(' ').first.length;
  return prev.end + 1 + firstWord > width - _reflowMargin;
}
