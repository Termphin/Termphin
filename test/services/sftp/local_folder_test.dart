import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/sftp/local_folder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync('folder_test'));
  tearDown(() => temp.deleteSync(recursive: true));

  group('a folder on a desktop', () {
    test('is read whole, empty folders too, links left out', () async {
      final root = Directory('${temp.path}/site')..createSync();
      File('${root.path}/index.html').writeAsStringSync('hi');
      Directory('${root.path}/css/old').createSync(recursive: true);
      File('${root.path}/css/main.css').writeAsStringSync('a{}');
      Link('${root.path}/loop').createSync(root.path);

      for (final path in [root.path, '${root.path}/']) {
        final folder = await readLocalFolder(path);
        expect(
          folder.folders,
          unorderedEquals(['site', 'site/css', 'site/css/old']),
        );
        expect([
          for (final file in folder.files) file.name,
        ], unorderedEquals(['site/index.html', 'site/css/main.css']));
      }
    });
  });

  group('a folder from a phone', () {
    const channel = MethodChannel('dev.termphin.termphin/folders');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('a file by its path is read straight', () async {
      final file = File('${temp.path}/a.txt')..writeAsStringSync('straight');
      final folder = pickedFolder({
        'name': 'site',
        'entries': [
          {'path': 'css', 'folder': true},
          {'path': 'css/a.txt', 'folder': false, 'uri': file.path, 'size': 8},
        ],
      });

      expect(folder.folders, ['site', 'site/css']);
      expect(folder.files.single.name, 'site/css/a.txt');
      expect(await folder.files.single.length(), 8);
      expect(await utf8.decodeStream(folder.files.single.open()), 'straight');
      expect(file.existsSync(), isTrue);
    });

    test('one by its address goes through a copy that is dropped', () async {
      final copy = File('${temp.path}/copy');
      final asked = <Object?>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        asked.add(call.arguments);
        copy.writeAsStringSync('copied');
        return copy.path;
      });
      final folder = pickedFolder({
        'name': 'site',
        'entries': [
          {'path': 'a.txt', 'folder': false, 'uri': 'content://x/1'},
        ],
      });
      expect(asked, isEmpty, reason: 'copied only when its turn comes');

      expect(await utf8.decodeStream(folder.files.single.open()), 'copied');
      expect(asked, [
        {'uri': 'content://x/1'},
      ]);
      expect(copy.existsSync(), isFalse);
    });

    test('one that cannot be copied fails as a file does', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: 'GONE', message: 'gone'),
      );
      final folder = pickedFolder({
        'name': 'site',
        'entries': [
          {'path': 'a.txt', 'folder': false, 'uri': 'content://x/1'},
        ],
      });

      await expectLater(
        folder.files.single.open().toList(),
        throwsA(isA<FileSystemException>()),
      );
    });
  });
}
