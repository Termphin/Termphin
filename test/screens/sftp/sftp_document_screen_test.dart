import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:termphin/screens/sftp/sftp_document_screen.dart';
import 'package:termphin/services/sftp/cancel_token.dart';
import 'package:termphin/services/sftp/sftp_service.dart';
import 'package:termphin/utils/file_type.dart';
import 'package:termphin/widgets/sftp/pdf_pages.dart';

import '../../support/test_app.dart';

class _Server implements SftpService {
  final asked = <String>[];
  String? savedAt;
  Object? error;

  @override
  Future<void> downloadFile(
    String remotePath,
    String localPath, {
    void Function(int received, int? total)? onProgress,
    CancelToken? cancel,
    bool resumable = false,
  }) async {
    asked.add(remotePath);
    if (error case final error?) throw error;
    savedAt = localPath;
    await File(localPath).writeAsString('%PDF');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// One grey pixel.
final _png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, //
  0x3A, 0x7E, 0x9B, 0x55, 0, 0, 0, 0x0A, 0x49, 0x44, 0x41, 0x54, //
  0x78, 0x9C, 0x63, 0x68, 0, 0, 0, 0x82, 0, 0x81, 0x77, 0xCD, 0x72, //
  0xB6, 0, 0, 0, 0, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  const channel = MethodChannel('dev.termphin.termphin/pdf');
  late _Server server;
  late List<MethodCall> calls;
  Object? refused;

  setUp(() {
    server = _Server();
    calls = [];
    refused = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'open':
              if (refused case final error?) throw error;
              return {
                'id': 7,
                'ratios': [1.4, 0.7, 1.4],
              };
            case 'render':
              return _png;
          }
          return null;
        });
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> open(WidgetTester tester, {int size = 4}) async {
    await pumpTestApp(
      tester,
      SftpDocumentScreen(
        sftp: server,
        path: '/srv/report.pdf',
        name: 'report.pdf',
        kind: PreviewKind.pdf,
        size: size,
      ),
    );
    await settle(tester);
  }

  testWidgets('shows the pages, and drops the file when it closes', (
    tester,
  ) async {
    await open(tester);

    expect(find.byType(PdfPages), findsOneWidget);
    expect(server.asked, ['/srv/report.pdf']);
    final file = File(server.savedAt!);
    expect(file.existsSync(), isTrue);
    expect(
      calls
          .where((call) => call.method == 'render')
          .map((call) => (call.arguments as Map)['page']),
      contains(0),
    );

    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    expect(file.existsSync(), isFalse);
    expect(calls.last.method, 'close');
  });

  testWidgets('asks before it brings a large one over', (tester) async {
    await open(tester, size: kPreviewAskFrom);
    expect(server.asked, isEmpty);
    await tester.tap(find.text('Load it'));
    await settle(tester);

    expect(find.byType(PdfPages), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('says what is wrong with one it cannot show', (tester) async {
    for (final (code, text) in [
      ('LOCKED', 'This PDF is locked with a password.'),
      ('DAMAGED', 'This PDF cannot be read.'),
    ]) {
      refused = PlatformException(code: code);
      await open(tester);
      expect(find.text(text), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
  });

  testWidgets('one that did not arrive can be asked for again', (tester) async {
    server.error = Exception('sftp.errors.connectionLost');
    await open(tester);
    expect(find.textContaining('Connection to the server'), findsOneWidget);

    server.error = null;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.byType(PdfPages), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('a computer hands it to another app', (tester) async {
    final launched = <Object?>[];
    const launcher = MethodChannel('plugins.flutter.io/url_launcher_linux');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(launcher, (
      call,
    ) async {
      launched.add(call.arguments);
      return true;
    });
    await open(tester);

    expect(find.byType(PdfPages), findsNothing);
    expect(calls, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    await tester.runAsync(
      () => File(server.savedAt!).parent.delete(recursive: true),
    );
  }, variant: const TargetPlatformVariant({TargetPlatform.linux}));
}
