import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/services/sftp/download_location.dart';
import 'package:termphin/services/sftp/download_resume.dart';
import 'package:termphin/services/sftp/download_service.dart';
import 'package:termphin/services/sftp/sftp_service.dart';
import 'package:termphin/services/sftp/transfer_pool.dart';

import '../../support/sftp_fakes.dart';

/// A server whose connection drops after [dropAfter] bytes of a file.
class _DroppingClient extends FakeSftpClient {
  _DroppingClient(super.tree);

  int? dropAfter;
  final List<(String, int)> reads = [];

  @override
  Future<SftpFile> open(
    String path, {
    SftpFileOpenMode mode = SftpFileOpenMode.read,
  }) async => _DroppingFile(
    path: path,
    client: this,
    initial: tree.contents[path]!.codeUnits,
  );
}

class _DroppingFile extends FakeSftpOpenFile {
  _DroppingFile({required this.path, required this.client, super.initial});

  final String path;
  final _DroppingClient client;

  @override
  Future<Uint8List> readBytes({int? length, int offset = 0}) async {
    client.reads.add((path, offset));
    final limit = client.dropAfter;
    if (limit != null && offset + (length ?? 0) > limit) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      throw SftpStatusError(SftpStatusCode.connectionLost, 'gone');
    }
    return super.readBytes(length: length, offset: offset);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  const downloads = MethodChannel('dev.termphin.termphin/downloads');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Directory temp;
  late FakeSftpTree tree;
  late _DroppingClient client;
  late SftpService sftp;
  late DownloadResume resume;
  const size = kSmallFileLimit * 2;
  late String content;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    DownloadLocation.instance.invalidateCache();
    temp = await Directory.systemTemp.createTemp('termphin-resume-');
    messenger.setMockMethodCallHandler(pathChannel, (_) async => temp.path);
    messenger.setMockMethodCallHandler(downloads, (call) async {
      if (call.method != 'saveToDownloads') return null;
      final arguments = call.arguments as Map;
      final folder = Directory(
        '${temp.path}/Downloads/${arguments['relativePath'] ?? ''}',
      )..createSync(recursive: true);
      final saved = '${folder.path}/${arguments['fileName']}';
      File(arguments['sourcePath'] as String).copySync(saved);
      return saved;
    });
    content = String.fromCharCodes([
      for (var i = 0; i < size; i++) 97 + i ~/ 1000 % 26,
    ]);
    tree = FakeSftpTree(
      {
        '/srv': [
          sftpDir('data'),
          sftpFile('big.iso', size: size, modifyTime: 100),
        ],
        '/srv/data': [
          sftpFile('a.txt', size: 2, modifyTime: 1),
          sftpFile('big.bin', size: size, modifyTime: 2),
        ],
      },
      contents: {
        '/srv/big.iso': content,
        '/srv/data/a.txt': 'aa',
        '/srv/data/big.bin': content,
      },
    );
    client = _DroppingClient(tree);
    sftp = SftpService.test(FakeSftpSshClient(client), () async => client);
    resume = DownloadResume();
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(pathChannel, null);
    messenger.setMockMethodCallHandler(downloads, null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  Future<SavedDownload> download() => DownloadService.downloadSftpFile(
    sftp: sftp,
    remotePath: '/srv/big.iso',
    fileName: 'big.iso',
    resume: resume,
  );

  List<File> leftovers() => [
    for (final entry in temp.listSync())
      if (entry is File && entry.path.contains('/download_')) entry,
  ];

  test('goes on from where the connection dropped', () async {
    client.dropAfter = kSmallFileLimit;
    await expectLater(download(), throwsA(anything));
    final kept = leftovers().single.lengthSync();
    expect(kept, greaterThan(0));

    client
      ..dropAfter = null
      ..reads.clear();
    final saved = await download();

    expect(client.reads.first, ('/srv/big.iso', kept));
    expect(File(saved.uri!).readAsStringSync(), content);
    expect(leftovers(), isEmpty);
  });

  test('a file that changed meanwhile starts over', () async {
    client.dropAfter = kSmallFileLimit;
    await expectLater(download(), throwsA(anything));

    client
      ..dropAfter = null
      ..reads.clear();
    final changed = content.replaceAll('a', 'z');
    tree.contents['/srv/big.iso'] = changed;
    tree.children['/srv'] = [sftpFile('big.iso', size: size, modifyTime: 200)];
    final saved = await download();

    expect(client.reads.first, ('/srv/big.iso', 0));
    expect(File(saved.uri!).readAsStringSync(), changed);
    expect(leftovers(), isEmpty);
  });

  test('a folder skips what is saved and finishes the rest', () async {
    client.dropAfter = kSmallFileLimit;
    Future<SavedDownload> folder() => DownloadService.downloadSftpDirectory(
      sftp: sftp,
      remotePath: '/srv/data',
      folderName: 'data',
      resume: resume,
    );
    await expectLater(folder(), throwsA(anything));

    client
      ..dropAfter = null
      ..reads.clear();
    await folder();

    expect(client.reads.map((read) => read.$1), isNot(contains('a.txt')));
    expect(client.reads.first.$2, greaterThan(0));
    final saved = Directory('${temp.path}/Downloads/data').listSync();
    expect(
      saved.map((entry) => entry.path.split('/').last),
      unorderedEquals(['a.txt', 'big.bin']),
    );
    expect(
      File('${temp.path}/Downloads/data/big.bin').readAsStringSync(),
      content,
    );
  });

  test('nothing is kept once nobody can ask for it', () async {
    client.dropAfter = kSmallFileLimit;
    await expectLater(download(), throwsA(anything));
    expect(leftovers(), isNotEmpty);

    await resume.discard();

    expect(leftovers(), isEmpty);
  });
}
