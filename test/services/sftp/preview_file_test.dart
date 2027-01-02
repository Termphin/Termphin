import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/cancel_token.dart';
import 'package:termphin/services/sftp/preview_file.dart';
import 'package:termphin/services/sftp/sftp_service.dart';

class _Server implements SftpService {
  Object? error;

  @override
  Future<void> downloadFile(
    String remotePath,
    String localPath, {
    void Function(int received, int? total)? onProgress,
    CancelToken? cancel,
    bool resumable = false,
  }) async {
    await File(localPath).writeAsString(remotePath);
    if (error case final error?) throw error;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('preview_test'));
  tearDown(() => temp.deleteSync(recursive: true));

  test('only the ending of the name is taken', () async {
    Future<String> nameOf(String name) async {
      final file = await fetchPreview(
        _Server(),
        '/srv/x',
        name: name,
        within: temp,
      );
      return file.uri.pathSegments.last;
    }

    expect(await nameOf('Report of 2026.PDF'), 'file.pdf');
    expect(await nameOf('noending'), 'file');
    expect(await nameOf('odd.p"d/f'), 'file');
  });

  test('goes with its folder', () async {
    final file = await fetchPreview(
      _Server(),
      '/srv/x',
      name: 'x.pdf',
      within: temp,
    );
    expect(await file.readAsString(), '/srv/x');
    await dropPreview(file);

    expect(temp.listSync(), isEmpty);
    await dropPreview(file);
  });

  test('leaves nothing behind when it fails', () async {
    final server = _Server()..error = StateError('cut');
    await expectLater(
      fetchPreview(server, '/srv/x', name: 'x.pdf', within: temp),
      throwsStateError,
    );

    expect(temp.listSync(), isEmpty);
  });

  test('drops its own from before yesterday and nothing else', () async {
    final old = DateTime.now().subtract(const Duration(days: 3));
    Directory folder(String name, {required bool stale}) {
      final folder = Directory('${temp.path}/$name')..createSync();
      File('${folder.path}/file').writeAsStringSync('x');
      if (stale) {
        Process.runSync('touch', ['-d', old.toIso8601String(), folder.path]);
      }
      return folder;
    }

    final mine = folder('termphin-preview-old', stale: true);
    final fresh = folder('termphin-preview-new', stale: false);
    final other = folder('someone-else', stale: true);
    await fetchPreview(_Server(), '/srv/x', name: 'x.pdf', within: temp);

    expect(mine.existsSync(), isFalse);
    expect(fresh.existsSync(), isTrue);
    expect(other.existsSync(), isTrue);
  }, testOn: 'linux || mac-os');
}
