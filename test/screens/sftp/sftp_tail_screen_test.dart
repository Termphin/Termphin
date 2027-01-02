import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart' as re;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/screens/sftp/sftp_tail_screen.dart';
import 'package:termphin/services/settings/editor_settings.dart';
import 'package:termphin/services/sftp/sftp_service.dart';

import '../../support/sftp_fakes.dart';
import '../../support/test_app.dart';

void main() {
  late FakeSftpTree tree;
  late FakeSftpClient client;

  void write(String text) {
    tree.contents['/var/log/app.log'] = text;
    tree.children['/var/log'] = [
      sftpFile('app.log', size: utf8.encode(text).length),
    ];
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await editorSettings.load();
    tree = FakeSftpTree({'/var/log': []});
    client = FakeSftpClient(tree);
  });

  Future<void> open(WidgetTester tester) async {
    await pumpTestApp(
      tester,
      SftpTailScreen(
        sftp: SftpService(FakeSftpSshClient(client)),
        path: '/var/log/app.log',
        name: 'app.log',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    addTearDown(() => tester.pumpWidget(const SizedBox()));
  }

  re.CodeEditor editor(WidgetTester tester) =>
      tester.widget(find.byType(re.CodeEditor));

  testWidgets('shows the end and what is added to it', (tester) async {
    write('one\ntwo\n');
    await open(tester);
    expect(editor(tester).controller!.text, 'one\ntwo');
    expect(editor(tester).readOnly, isTrue);

    write('one\ntwo\nthree\n');
    await tester.pump(kTailPollEvery);
    await tester.pump(const Duration(milliseconds: 50));
    expect(editor(tester).controller!.text, 'one\ntwo\nthree');
  });

  testWidgets('stays where the reader is, and goes along at the end', (
    tester,
  ) async {
    String lines(int count) =>
        [for (var i = 0; i < count; i++) 'line $i\n'].join();
    write(lines(200));
    await open(tester);
    await tester.pump();
    final position = editor(tester).scrollController!.verticalScroller.position;
    expect(position.pixels, closeTo(position.maxScrollExtent, 1));

    write(lines(260));
    await tester.pump(kTailPollEvery);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    expect(position.pixels, closeTo(position.maxScrollExtent, 1));

    position.jumpTo(100);
    write(lines(300));
    await tester.pump(kTailPollEvery);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    expect(position.pixels, 100);
  });

  testWidgets('can be told to stop following', (tester) async {
    write('one\n');
    await open(tester);
    await tester.tap(find.byTooltip('Stop following'));
    write('one\ntwo\n');
    await tester.pump(kTailPollEvery * 2);
    await tester.pump(const Duration(milliseconds: 50));
    expect(editor(tester).controller!.text, 'one');

    await tester.tap(find.byTooltip('Follow new lines'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(editor(tester).controller!.text, 'one\ntwo');
  });

  testWidgets('does not read while the app is in the background', (
    tester,
  ) async {
    write('one\n');
    await open(tester);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    write('one\ntwo\n');
    await tester.pump(kTailPollEvery * 2);
    expect(editor(tester).controller!.text, 'one');

    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(kTailPollEvery);
    await tester.pump(const Duration(milliseconds: 50));
    expect(editor(tester).controller!.text, 'one\ntwo');
  });

  testWidgets('a file that cannot be read says so and can be tried again', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('File or directory not found.'), findsOneWidget);

    write('back\n');
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(editor(tester).controller!.text, 'back');
  });

  testWidgets('an empty file says that it is', (tester) async {
    write('');
    await open(tester);

    expect(find.text('This file is empty'), findsOneWidget);
  });
}
