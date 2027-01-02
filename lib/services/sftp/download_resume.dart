import 'dart:io';

import 'package:dartssh2/dartssh2.dart';

/// What a download that failed had already brought over, held by whoever may
/// try it again: the files that are saved, and the beginnings of the ones
/// that were not finished.
///
/// A beginning is only good for the same file, so it is kept with the size
/// and time of change the server gave, and not at all when it gave none.
class DownloadResume {
  /// Remote path to where it was saved.
  final Map<String, String?> _landed = {};
  final Map<String, _Partial> _partials = {};

  bool hasLanded(String remotePath) => _landed.containsKey(remotePath);

  String? landedAt(String remotePath) => _landed[remotePath];

  void landed(String remotePath, String? savedAt) {
    _landed[remotePath] = savedAt;
    _partials.remove(remotePath);
  }

  /// Where to put [remotePath], which is [attrs] now: the file with its
  /// beginning if there is one, else [fresh].
  Future<String> target(
    String remotePath,
    SftpFileAttrs attrs, {
    required String fresh,
  }) async {
    final kept = _partials.remove(remotePath);
    if (kept != null) {
      if (kept.size == attrs.size && kept.modifyTime == attrs.modifyTime) {
        _partials[remotePath] = kept;
        return kept.localPath;
      }
      await _delete(kept.localPath);
    }
    final (size, modifyTime) = (attrs.size, attrs.modifyTime);
    if (size != null && modifyTime != null) {
      _partials[remotePath] = _Partial(fresh, size, modifyTime);
    }
    return fresh;
  }

  /// Whether what is there of [remotePath] can be used by another try.
  bool keeps(String remotePath) => _partials.containsKey(remotePath);

  void forget(String remotePath) => _partials.remove(remotePath);

  /// Deletes what was kept.
  Future<void> discard() async {
    final paths = [for (final kept in _partials.values) kept.localPath];
    _partials.clear();
    for (final path in paths) {
      await _delete(path);
    }
  }

  Future<void> _delete(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      return;
    }
  }
}

class _Partial {
  const _Partial(this.localPath, this.size, this.modifyTime);

  final String localPath;
  final int size;
  final int modifyTime;
}
