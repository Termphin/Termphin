import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/file_tail.dart';
import 'package:termphin/services/sftp/sftp_service.dart';

class _OneFile implements SftpService {
  _OneFile(String text) : bytes = utf8.encode(text);

  List<int> bytes;
  final List<(int, int)> reads = [];
  Object? nextError;

  void append(String text) => bytes = [...bytes, ...utf8.encode(text)];

  @override
  Future<SftpFileAttrs> stat(String path, {bool followLink = true}) async {
    final error = nextError;
    nextError = null;
    if (error != null) throw error;
    return SftpFileAttrs(size: bytes.length);
  }

  @override
  Future<Uint8List> readRange(String path, int offset, int length) async {
    reads.add((offset, length));
    await Future<void>.delayed(Duration.zero);
    return Uint8List.fromList(
      bytes.sublist(offset, min(offset + length, bytes.length)),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a short file is held whole', () async {
    final tail = FileTail(_OneFile('one\ntwo\n'), '/log');
    await tail.load();

    expect(tail.lines, ['one', 'two']);
    expect(tail.hasEarlier, isFalse);
    expect(tail.shown, tail.size);
  });

  test('an empty file is one empty line', () async {
    final tail = FileTail(_OneFile(''), '/log');
    await tail.load();

    expect(tail.lines, ['']);
    expect(tail.size, 0);
  });

  test('only the end of a long one is read, from a whole line on', () async {
    final file = _OneFile('first line\nsecond line\nthird line\n');
    final tail = FileTail(file, '/log', chunk: 15);
    await tail.load();

    expect(tail.lines, ['third line']);
    expect(tail.hasEarlier, isTrue);
    expect(file.reads, hasLength(1));
  });

  test('a line longer than what is held is shown as far as it goes', () async {
    final tail = FileTail(_OneFile('x' * 50), '/log', chunk: 10);
    await tail.load();

    expect(tail.lines, ['x' * 10]);
  });

  test('reads back to the start', () async {
    final tail = FileTail(
      _OneFile('first line\nsecond line\nthird line\n'),
      '/log',
      chunk: 15,
    );
    await tail.load();
    await tail.loadEarlier();
    expect(tail.lines, ['second line', 'third line']);
    await tail.loadEarlier();

    expect(tail.lines, ['first line', 'second line', 'third line']);
    expect(tail.hasEarlier, isFalse);
  });

  test('polling adds only what is new', () async {
    final file = _OneFile('one\n');
    final tail = FileTail(file, '/log');
    await tail.load();
    expect(await tail.poll(), isFalse);

    file
      ..append('tw')
      ..reads.clear();
    expect(await tail.poll(), isTrue);
    expect(tail.lines, ['one', 'tw']);
    file.append('o\n');
    await tail.poll();

    expect(tail.lines, ['one', 'two']);
    expect(file.reads, [(4, 2), (6, 2)]);
  });

  test('a letter cut in half by a poll is whole after the next', () async {
    final file = _OneFile('');
    final tail = FileTail(file, '/log');
    await tail.load();
    final letter = utf8.encode('ż');
    file.bytes = [letter.first];
    await tail.poll();
    file.bytes = letter;
    await tail.poll();

    expect(tail.lines, ['ż']);
  });

  test('a file that was started over is read over', () async {
    final file = _OneFile('old one\nold two\n');
    final tail = FileTail(file, '/log');
    await tail.load();
    file.bytes = utf8.encode('new\n');

    expect(await tail.poll(), isTrue);
    expect(tail.lines, ['new']);
    expect(tail.size, 4);
  });

  test('what is oldest goes once it holds too much', () async {
    final file = _OneFile('aaaa\nbbbb\n');
    final tail = FileTail(file, '/log', limit: 12);
    await tail.load();
    file.append('cccc\n');
    await tail.poll();

    expect(tail.shown, 12);
    expect(tail.lines, ['bbbb', 'cccc']);
    expect(tail.hasEarlier, isFalse, reason: 'there is no room for it');
  });

  test('more at once than it may hold is read from the end', () async {
    final file = _OneFile('a\n');
    final tail = FileTail(file, '/log', chunk: 6, limit: 12);
    await tail.load();
    file.append('${'b\n' * 20}last\n');
    await tail.poll();

    expect(tail.lines, ['last']);
    expect(tail.size, file.bytes.length);
  });

  test('colour codes and window titles are left out', () async {
    final tail = FileTail(
      _OneFile('\u001B[31mred\u001B[0m\n\u001B]0;title\u0007plain\n'),
      '/log',
    );
    await tail.load();

    expect(tail.lines, ['red', 'plain']);
  });

  test('reads at the same time wait for one another', () async {
    final file = _OneFile('first line\nsecond line\nthird line\n');
    final tail = FileTail(file, '/log', chunk: 15);
    await tail.load();
    file.append('fourth line\n');
    await Future.wait([tail.poll(), tail.loadEarlier(), tail.poll()]);

    expect(tail.lines, ['second line', 'third line', 'fourth line']);
  });

  test('a look that fails does not stop the next', () async {
    final file = _OneFile('one\n');
    final tail = FileTail(file, '/log');
    await tail.load();
    file
      ..append('two\n')
      ..nextError = StateError('gone');

    await expectLater(tail.poll(), throwsStateError);
    expect(await tail.poll(), isTrue);
    expect(tail.lines, ['one', 'two']);
  });
}
