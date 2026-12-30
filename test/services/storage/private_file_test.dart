import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/storage/private_file.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('termphin-private-');
  });

  tearDown(() => directory.delete(recursive: true));

  test('only its owner can read what is written, new file or old', () async {
    final path = '${directory.path}/backup.json';
    await writePrivateFile(path, Uint8List.fromList([1, 2]));
    expect(await File(path).readAsBytes(), [1, 2]);
    expect((await File(path).stat()).mode & 0x1FF, 0x180);

    await Process.run('chmod', ['644', path]);
    await writePrivateFile(path, Uint8List.fromList([3]));
    expect(await File(path).readAsBytes(), [3]);
    expect((await File(path).stat()).mode & 0x1FF, 0x180);
  }, skip: Platform.isWindows);
}
