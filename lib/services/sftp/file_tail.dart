import 'dart:convert';
import 'dart:typed_data';

import 'sftp_service.dart';

final _ansi = RegExp(
  '\u001B(?:\\[[0-?]*[ -/]*[@-~]|\\][^\u0007\u001B]*(?:\u0007|\u001B\\\\)|[@-Z\\\\-_])',
);

/// The last part of a file that may be far too long to open, and what is added
/// to it from now on.
class FileTail {
  FileTail(
    this._sftp,
    this._path, {
    this.chunk = 256 * 1024,
    this.limit = 8 * 1024 * 1024,
  });

  final SftpService _sftp;
  final String _path;

  /// How much is read at a time.
  final int chunk;

  /// How much is held at most. What is older makes room for what is new.
  final int limit;

  Uint8List _bytes = Uint8List(0);
  int _start = 0;
  int _size = 0;
  Future<void> _last = Future.value();

  /// How long the whole file is.
  int get size => _size;

  /// How much of it is held.
  int get shown => _bytes.length;

  bool get hasEarlier => _start > 0 && _bytes.length < limit;

  /// The lines held, without the colour codes a log may carry. The first one
  /// is left out when it starts before what is held.
  List<String> get lines {
    var from = 0;
    if (_start > 0) {
      final end = _bytes.indexOf(0x0A);
      if (end >= 0) from = end + 1;
    }
    final text = utf8
        .decode(Uint8List.sublistView(_bytes, from), allowMalformed: true)
        .replaceAll(_ansi, '');
    final all = const LineSplitter().convert(text);
    return all.isEmpty ? const [''] : all;
  }

  /// Reads the end of the file as it is now.
  Future<void> load() => _once(() async {
    await _loadEnd((await _sftp.stat(_path)).size ?? 0);
    return true;
  });

  Future<void> _loadEnd(int size) async {
    final start = size > chunk ? size - chunk : 0;
    final bytes = await _sftp.readRange(_path, start, size - start);
    _bytes = bytes;
    _start = start;
    _size = start + bytes.length;
  }

  /// Reads what was added since. True when there is something else to show: a
  /// file that got shorter was started over, and is read over.
  Future<bool> poll() => _once(() async {
    final size = (await _sftp.stat(_path)).size ?? 0;
    final added = size - _size;
    if (added == 0) return false;
    if (added < 0 || added > limit) {
      await _loadEnd(size);
      return true;
    }
    final bytes = await _sftp.readRange(_path, _size, added);
    if (bytes.isEmpty) return false;
    _size += bytes.length;
    final all = BytesBuilder(copy: false)
      ..add(_bytes)
      ..add(bytes);
    _bytes = all.takeBytes();
    final over = _bytes.length - limit;
    if (over > 0) {
      _bytes = Uint8List.sublistView(_bytes, over);
      _start += over;
    }
    return true;
  });

  /// Reads the part before what is held.
  Future<void> loadEarlier() => _once(() async {
    if (!hasEarlier) return false;
    final start = _start > chunk ? _start - chunk : 0;
    final bytes = await _sftp.readRange(_path, start, _start - start);
    if (bytes.length != _start - start) return false;
    _bytes =
        (BytesBuilder(copy: false)
              ..add(bytes)
              ..add(_bytes))
            .takeBytes();
    _start = start;
    return true;
  });

  /// One read at a time: two would each work from what the other changes.
  Future<bool> _once(Future<bool> Function() read) {
    final next = _last.then((_) => read());
    _last = next.then<void>((_) {}, onError: (_) {});
    return next;
  }
}
