import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/cancel_token.dart';
import 'package:termphin/services/sftp/download_service.dart';
import 'package:termphin/services/sftp/sftp_service.dart';
import 'package:termphin/services/sftp/transfer_pool.dart';
import 'package:termphin/services/sftp/upload_batch.dart';
import 'package:termphin/services/sftp/upload_plan.dart';

import '../../support/sftp_fakes.dart';

PlannedUpload _planned(String name, String text, {bool sized = true}) => (
  file: LocalUpload(
    name: name,
    open: () => Stream.value(text.codeUnits),
    length: () async => sized ? text.length : null,
  ),
  remotePath: '/home/user/$name',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSftpTree tree;
  late SftpService sftp;
  late List<TransferProgress> progress;
  late List<String> landed;

  setUp(() async {
    tree = FakeSftpTree({'/home/user': []});
    sftp = SftpService(FakeSftpSshService(FakeSftpClient(tree)).client!);
    progress = [];
    landed = [];
  });

  Future<void> upload(
    List<PlannedUpload> files, {
    List<String> folders = const [],
    CancelToken? cancel,
    void Function(TransferProgress progress)? onProgress,
  }) => uploadBatch(
    sftp: sftp,
    files: files,
    folders: folders,
    label: 'batch',
    completeTarget: 'batch',
    cancel: cancel ?? CancelToken(),
    onProgress: (update) {
      progress.add(update);
      onProgress?.call(update);
    },
    onLanded: landed.add,
  );

  test('progress runs across the files and never steps back', () async {
    await upload([_planned('a.txt', 'aaaa'), _planned('b.txt', 'bbbbbb')]);

    expect(tree.contents['/home/user/a.txt'], 'aaaa');
    expect(tree.contents['/home/user/b.txt'], 'bbbbbb');
    final bytes = [for (final p in progress) p.bytes];
    expect(bytes, [...bytes]..sort());
    expect(bytes.last, 10);
    expect(progress.every((p) => p.totalBytes == 10), isTrue);
    expect(progress.last.fraction, 1.0);
    expect(landed, unorderedEquals(['/home/user/a.txt', '/home/user/b.txt']));
  });

  test('one file of unknown size makes the total unknown', () async {
    await upload([
      _planned('a.txt', 'aaaa', sized: false),
      _planned('b.txt', 'bb'),
    ]);

    expect(progress.every((p) => p.totalBytes == null), isTrue);
    expect(progress.every((p) => p.fraction == null), isTrue);
    expect(progress.last.bytes, 6);
  });

  test('folders are made first, and only the missing ones', () async {
    tree.children['/home/user']!.add(sftpDir('there'));
    tree.children['/home/user/there'] = [];

    await upload(
      [_planned('there/new/a.txt', 'a')],
      folders: ['/home/user/there', '/home/user/there/new'],
    );

    expect(tree.children['/home/user/there/new'], isNotNull);
    expect(landed, [
      '/home/user/there',
      '/home/user/there/new',
      '/home/user/there/new/a.txt',
    ]);
  });

  test('a cancelled batch says what had already landed', () async {
    final cancel = CancelToken();
    final large = 'a' * kSmallFileLimit;
    await expectLater(
      upload(
        [_planned('a.txt', large), _planned('b.txt', large)],
        cancel: cancel,
        onProgress: (update) {
          if (update.itemIndex == 2) cancel.cancel();
        },
      ),
      throwsA(isA<TransferCancelled>()),
    );

    expect(landed, ['/home/user/a.txt']);
    expect(tree.contents.containsKey('/home/user/b.txt'), isFalse);
  });
}
