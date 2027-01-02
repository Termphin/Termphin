import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pinenacl/ed25519.dart' as nacl;
import 'package:termphin/services/platform/appcast_parser.dart';
import 'package:termphin/services/platform/linux_self_updater.dart';
import 'package:termphin/utils/platform_info.dart';

String _buildAppcast({
  required String version,
  required String build,
  required String url,
  required String signature,
  required int length,
  String os = 'linux',
}) =>
    '''<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Termphin</title>
    <item>
      <title>Termphin $version</title>
      <sparkle:version>$build</sparkle:version>
      <sparkle:shortVersionString>$version</sparkle:shortVersionString>
      <enclosure url="$url" length="$length" type="application/octet-stream" sparkle:os="$os" sparkle:edSignature="$signature"/>
    </item>
  </channel>
</rss>
''';

void main() {
  group('appcast_parser', () {
    test('picks newest matching OS entry and decodes XML entities', () {
      const xml = '''<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <item>
      <sparkle:version>950</sparkle:version>
      <sparkle:shortVersionString>2.0.0</sparkle:shortVersionString>
      <enclosure url="https://example.com/Termphin.dmg" length="10" sparkle:os="macos" sparkle:edSignature="macsig=="/>
    </item>
    <item>
      <sparkle:version>900</sparkle:version>
      <sparkle:shortVersionString>1.16.1</sparkle:shortVersionString>
      <enclosure url="https://example.com/a.AppImage?x=1&amp;y=2" length="20" sparkle:os="linux" sparkle:edSignature="sig1=="/>
    </item>
    <item>
      <sparkle:version>902</sparkle:version>
      <sparkle:shortVersionString>1.17.0</sparkle:shortVersionString>
      <enclosure url="https://example.com/b.AppImage?x=1&amp;y=2" length="30" sparkle:os="linux" sparkle:edSignature="sig2=="/>
    </item>
  </channel>
</rss>
''';

      final entry = parseAppcast(xml, os: 'linux');
      expect(entry, isNotNull);
      expect(entry!.buildNumber, '902');
      expect(entry.version, '1.17.0');
      expect(
        entry.downloadUrl.toString(),
        'https://example.com/b.AppImage?x=1&y=2',
      );
      expect(entry.length, 30);
      expect(entry.edSignature, 'sig2==');
    });

    test('compares build numbers numerically and falls back to semver', () {
      final entry = AppcastEntry(
        version: '1.17.0',
        buildNumber: '100',
        downloadUrl: Uri.parse('https://example.com/a.AppImage'),
        edSignature: 'sig==',
      );

      expect(
        isNewerAppcastEntry(
          entry,
          currentBuild: '99',
          currentVersion: '1.16.1',
        ),
        isTrue,
      );
      expect(
        isNewerAppcastEntry(
          entry,
          currentBuild: '100',
          currentVersion: '1.16.1',
        ),
        isFalse,
      );
    });
  });

  group('LinuxSelfUpdater', () {
    test('allows only HTTPS or loopback HTTP URIs', () {
      expect(
        LinuxSelfUpdater.isAllowedUri(
          Uri.parse('https://github.com/Termphin/Termphin/releases/latest'),
        ),
        isTrue,
      );
      expect(
        LinuxSelfUpdater.isAllowedUri(Uri.parse('http://127.0.0.1:8080/feed')),
        isTrue,
      );
      expect(
        LinuxSelfUpdater.isAllowedUri(Uri.parse('http://localhost/feed')),
        isTrue,
      );
      expect(
        LinuxSelfUpdater.isAllowedUri(Uri.parse('http://example.com/feed')),
        isFalse,
      );
      expect(
        LinuxSelfUpdater.isAllowedUri(Uri.parse('file:///tmp/app.AppImage')),
        isFalse,
      );
    });

    test(
      'verifies Ed25519 signature and atomically replaces AppImage',
      () async {
        final dir = Directory.systemTemp.createTempSync('termphin-updater-');
        addTearDown(() => dir.deleteSync(recursive: true));

        final target = File('${dir.path}/Termphin.AppImage');
        await target.writeAsBytes(utf8.encode('old-appimage-binary'));

        final signingKey = nacl.SigningKey.generate();
        final pubBase64 = base64Encode(signingKey.verifyKey.asTypedList);
        final newPayload = utf8.encode('new-appimage-binary-v2');
        final sigBytes = signingKey
            .sign(Uint8List.fromList(newPayload))
            .signature;
        final sigBase64 = base64Encode(sigBytes.asTypedList);

        late HttpServer server;
        server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        final baseUrl = 'http://127.0.0.1:${server.port}';
        server.listen((req) async {
          if (req.uri.path == '/appcast-linux.xml') {
            req.response
              ..statusCode = HttpStatus.ok
              ..write(
                _buildAppcast(
                  version: '1.17.0',
                  build: '901',
                  url: '$baseUrl/Termphin.AppImage',
                  signature: sigBase64,
                  length: newPayload.length,
                ),
              );
          } else if (req.uri.path == '/Termphin.AppImage') {
            req.response
              ..statusCode = HttpStatus.ok
              ..add(newPayload);
          } else {
            req.response.statusCode = HttpStatus.notFound;
          }
          await req.response.close();
        });

        var madeExecutablePath = '';
        final updater = LinuxSelfUpdater(
          appImagePath: target.path,
          feedUri: Uri.parse('$baseUrl/appcast-linux.xml'),
          publicKeyBase64: pubBase64,
          readPackageInfo: () async => (version: '1.16.1', buildNumber: '900'),
          makeExecutable: (path) async {
            madeExecutablePath = path;
            final res = await Process.run('chmod', ['+x', path]);
            expect(res.exitCode, 0);
          },
        );

        final update = await updater.checkForUpdate();
        expect(update, isNotNull);
        expect(update!.buildNumber, '901');

        final progressEvents = <LinuxUpdateProgress>[];
        await updater.downloadAndInstall(
          update,
          onProgress: progressEvents.add,
        );

        expect(progressEvents.first.stage, LinuxUpdateStage.downloading);
        expect(progressEvents.last.stage, LinuxUpdateStage.verifying);
        expect(progressEvents.last.fraction, 1.0);
        expect(madeExecutablePath, contains('.Termphin.AppImage.update.'));
        expect(await target.readAsBytes(), newPayload);
        expect(
          dir.listSync().where((e) => e.path.contains('.update.')),
          isEmpty,
        );
        final stat = await target.stat();
        expect(stat.mode & 0x49, isNonZero);
      },
    );

    test(
      'rejects tampered payload and keeps original AppImage untouched',
      () async {
        final dir = Directory.systemTemp.createTempSync(
          'termphin-updater-bad-',
        );
        addTearDown(() => dir.deleteSync(recursive: true));

        final originalBytes = utf8.encode('good-existing-appimage');
        final target = File('${dir.path}/Termphin.AppImage');
        await target.writeAsBytes(originalBytes);

        final signingKey = nacl.SigningKey.generate();
        final pubBase64 = base64Encode(signingKey.verifyKey.asTypedList);
        final expectedPayload = utf8.encode('authentic-payload');
        final tamperedPayload = utf8.encode('tampered!-payload');
        final sigBase64 = base64Encode(
          signingKey
              .sign(Uint8List.fromList(expectedPayload))
              .signature
              .asTypedList,
        );

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        final baseUrl = 'http://127.0.0.1:${server.port}';
        server.listen((req) async {
          req.response
            ..statusCode = HttpStatus.ok
            ..add(tamperedPayload);
          await req.response.close();
        });

        final updater = LinuxSelfUpdater(
          appImagePath: target.path,
          feedUri: Uri.parse('$baseUrl/appcast-linux.xml'),
          publicKeyBase64: pubBase64,
          readPackageInfo: () async => (version: '1.16.1', buildNumber: '900'),
        );

        final entry = AppcastEntry(
          version: '1.17.0',
          buildNumber: '901',
          downloadUrl: Uri.parse('$baseUrl/Termphin.AppImage'),
          edSignature: sigBase64,
          length: expectedPayload.length,
        );

        await expectLater(
          updater.downloadAndInstall(entry),
          throwsA(isA<LinuxUpdateException>()),
        );
        expect(await target.readAsBytes(), originalBytes);
        expect(
          dir.listSync().where((e) => e.path.contains('.update.')),
          isEmpty,
        );
      },
    );

    test(
      'cancelling mid-download cleans up temp file and keeps existing AppImage',
      () async {
        final dir = Directory.systemTemp.createTempSync(
          'termphin-updater-cancel-',
        );
        addTearDown(() => dir.deleteSync(recursive: true));

        final originalBytes = utf8.encode('good-existing-appimage');
        final target = File('${dir.path}/Termphin.AppImage');
        await target.writeAsBytes(originalBytes);

        final signingKey = nacl.SigningKey.generate();
        final pubBase64 = base64Encode(signingKey.verifyKey.asTypedList);
        final sigBase64 = base64Encode(
          signingKey.sign(Uint8List.fromList([1, 2, 3])).signature.asTypedList,
        );

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        final firstChunkSent = Completer<void>();
        server.listen((req) async {
          req.response.statusCode = HttpStatus.ok;
          req.response.contentLength = 1024;
          req.response.add(List<int>.filled(64, 1));
          await req.response.flush();
          if (!firstChunkSent.isCompleted) firstChunkSent.complete();
        });

        final cancelToken = LinuxUpdateCancelToken();
        final updater = LinuxSelfUpdater(
          appImagePath: target.path,
          feedUri: Uri.parse(
            'http://127.0.0.1:${server.port}/appcast-linux.xml',
          ),
          publicKeyBase64: pubBase64,
          readPackageInfo: () async => (version: '1.16.1', buildNumber: '900'),
        );

        final entry = AppcastEntry(
          version: '1.17.0',
          buildNumber: '901',
          downloadUrl: Uri.parse(
            'http://127.0.0.1:${server.port}/Termphin.AppImage',
          ),
          edSignature: sigBase64,
          length: 1024,
        );

        final future = updater.downloadAndInstall(
          entry,
          cancelToken: cancelToken,
        );
        await firstChunkSent.future;
        cancelToken.cancel();

        await expectLater(
          future,
          throwsA(isA<LinuxUpdateCancelledException>()),
        );
        expect(await target.readAsBytes(), originalBytes);
        expect(
          dir.listSync().where((e) => e.path.contains('.update.')),
          isEmpty,
        );
      },
    );
  });

  group('installed by the install script', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('termphin-install-');
      File('${root.path}/$kLinuxInstallMarker').writeAsStringSync('{}');
    });

    tearDown(() => root.deleteSync(recursive: true));

    Future<Uint8List> archive(String content, {bool binary = true}) async {
      final source = Directory.systemTemp.createTempSync('termphin-src-');
      addTearDown(() => source.deleteSync(recursive: true));
      final top = Directory('${source.path}/termphin')..createSync();
      if (binary) File('${top.path}/termphin').writeAsStringSync(content);
      File('${top.path}/readme').writeAsStringSync(content);
      final out = '${source.path}/out.tar.gz';
      final result = await Process.run('tar', [
        '-czf',
        out,
        '-C',
        source.path,
        'termphin',
      ]);
      expect(result.exitCode, 0);
      return File(out).readAsBytesSync();
    }

    void installed(String name) {
      Directory('${root.path}/versions/$name').createSync(recursive: true);
      File('${root.path}/versions/$name/termphin').writeAsStringSync(name);
    }

    void pointCurrentAt(String name) {
      final link = Link('${root.path}/current');
      if (link.existsSync()) link.deleteSync();
      link.createSync('versions/$name');
    }

    String current() =>
        File('${root.path}/current/termphin').readAsStringSync();

    test('a binary in a version folder belongs to the folder holding the '
        'marker; anything else does not', () {
      installed('1.17.0+34');
      expect(
        installRootFor('${root.path}/versions/1.17.0+34/termphin'),
        root.path,
      );
      File('${root.path}/$kLinuxInstallMarker').deleteSync();
      expect(installRootFor('${root.path}/versions/1.17.0+34/termphin'), null);
      expect(installRootFor('/opt/termphin/termphin'), null);
    });

    test('a new version goes beside the running one, current switches to '
        'it, the one before stays and any older goes', () async {
      installed('1.16.0+30');
      installed('1.17.0+34');
      pointCurrentAt('1.17.0+34');

      await installLinuxRelease(
        await archive('new'),
        root: root.path,
        name: '1.17.1+35',
      );

      expect(current(), 'new');
      expect(Link('${root.path}/current').targetSync(), 'versions/1.17.1+35');
      final left = Directory('${root.path}/versions')
          .listSync()
          .map((e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last)
          .toSet();
      expect(left, {'1.17.0+34', '1.17.1+35'});
      expect(
        root.listSync().where((e) => e.path.contains('.update.')),
        isEmpty,
      );
    });

    test('an archive without the app leaves the running version as it '
        'was', () async {
      installed('1.17.0+34');
      pointCurrentAt('1.17.0+34');

      await expectLater(
        installLinuxRelease(
          await archive('broken', binary: false),
          root: root.path,
          name: '1.17.1+35',
        ),
        throwsA(isA<LinuxUpdateException>()),
      );

      expect(current(), '1.17.0+34');
      expect(
        Directory('${root.path}/versions').listSync().map(
          (e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last,
        ),
        ['1.17.0+34'],
      );
    });

    test('an update is downloaded, checked, switched to and relaunched '
        'from current', () async {
      installed('1.17.0+34');
      pointCurrentAt('1.17.0+34');
      final payload = await archive('new');
      final signingKey = nacl.SigningKey.generate();
      final pubBase64 = base64Encode(signingKey.verifyKey.asTypedList);
      final sigBase64 = base64Encode(
        signingKey.sign(payload).signature.asTypedList,
      );
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final baseUrl = 'http://127.0.0.1:${server.port}';
      server.listen((req) async {
        if (req.uri.path == '/appcast-linux-tar.xml') {
          req.response.write(
            _buildAppcast(
              version: '1.17.1',
              build: '35',
              url: '$baseUrl/Termphin-linux-x86_64.tar.gz',
              signature: sigBase64,
              length: payload.length,
            ),
          );
        } else {
          req.response.add(payload);
        }
        await req.response.close();
      });
      var relaunched = '';
      final updater = LinuxSelfUpdater(
        installRoot: root.path,
        feedUri: Uri.parse('$baseUrl/appcast-linux-tar.xml'),
        publicKeyBase64: pubBase64,
        readPackageInfo: () async => (version: '1.17.0', buildNumber: '34'),
        relaunch: (path) async => relaunched = path,
      );

      final update = await updater.checkForUpdate();
      await updater.downloadAndInstall(update!);
      await updater.restartApp();

      expect(current(), 'new');
      expect(relaunched, '${root.path}/current/termphin');
    });

    test('a feed naming a version outside the install folder is '
        'refused', () async {
      installed('1.17.0+34');
      pointCurrentAt('1.17.0+34');
      final updater = LinuxSelfUpdater(
        installRoot: root.path,
        publicKeyBase64: base64Encode(
          nacl.SigningKey.generate().verifyKey.asTypedList,
        ),
      );

      await expectLater(
        updater.downloadAndInstall(
          AppcastEntry(
            version: '../../evil',
            buildNumber: '1',
            downloadUrl: Uri.parse('https://example.com/x.tar.gz'),
            edSignature: base64Encode(List<int>.filled(64, 0)),
          ),
        ),
        throwsA(isA<LinuxUpdateException>()),
      );
      expect(current(), '1.17.0+34');
    });
  });

  test('a relaunch waits for the old process to exit before starting the '
      'new one', () async {
    final dir = Directory.systemTemp.createTempSync('termphin-relaunch-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final marker = File('${dir.path}/started');
    final script = File('${dir.path}/new.sh')
      ..writeAsStringSync('#!/bin/sh\ntouch "${marker.path}"\n');
    await Process.run('chmod', ['+x', script.path]);
    final old = await Process.start('sleep', ['1']);

    await startAfterExit(old.pid, script.path);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(marker.existsSync(), isFalse);

    await old.exitCode;
    for (var i = 0; i < 30 && !marker.existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(marker.existsSync(), isTrue);
  });
}
