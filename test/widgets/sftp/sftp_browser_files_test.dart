import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/models/active_session.dart';
import 'package:termphin/screens/sftp/sftp_editor_screen.dart';
import 'package:termphin/screens/sftp/sftp_tail_screen.dart';
import 'package:termphin/services/settings/sftp_settings.dart';
import 'package:termphin/services/sftp/copy_between.dart';
import 'package:termphin/services/sftp/sftp_remote_ops.dart';
import 'package:termphin/services/sftp/sftp_service.dart';
import 'package:termphin/services/sftp/transfer_queue.dart';
import 'package:termphin/widgets/sftp/markdown_view.dart';
import 'package:termphin/widgets/sftp/sftp_browser_view.dart';
import 'package:termphin/widgets/sftp/sftp_folder_picker.dart';
import 'package:termphin/widgets/sftp/sftp_search_bar.dart';
import 'package:termphin/widgets/sftp/sftp_usage_sheet.dart';

import '../../support/fixtures.dart';
import '../../support/sftp_fakes.dart';
import '../../support/test_app.dart';

FakeCommandResult _shell(String command) => command.contains(execProbeMarker)
    ? (exitCode: 0, stdout: execProbeMarker, stderr: '')
    : (exitCode: 0, stdout: '', stderr: '');

/// An account that may only move files.
FakeCommandResult _noShell(String command) =>
    (exitCode: 1, stdout: '', stderr: 'This service allows sftp only.');

class _Harness {
  _Harness(
    this.tree, {
    FakeCommandResult Function(String command)? onCommand,
    FakeSftpClient Function(FakeSftpTree tree)? client,
    this.peers,
    this.onOpenTerminal,
    this.terminal,
  }) {
    sftp = client?.call(tree) ?? FakeSftpClient(tree);
    service = FakeSftpSshService(sftp);
    service.fakeClient.onCommand = onCommand ?? _shell;
  }

  final FakeSftpTree tree;
  late final FakeSftpClient sftp;
  late final FakeSftpSshService service;
  final List<SftpPeer> Function()? peers;
  final ValueChanged<String>? onOpenTerminal;
  final String? Function()? terminal;
  final queue = TransferQueue();
  final key = GlobalKey<SftpBrowserViewState>();

  SftpBrowserViewState get state => key.currentState!;

  List<String> get commands => [
    for (final command in service.fakeClient.commands)
      if (!command.contains(execProbeMarker)) command,
  ];

  List<String> names(String folder) => [
    for (final entry in tree.children[folder]!) entry.filename,
  ];

  Future<void> pump(WidgetTester tester) async {
    addTearDown(queue.dispose);
    await pumpTestApp(
      tester,
      Scaffold(
        body: SftpBrowserView(
          key: key,
          session: ActiveSessionView(
            id: 'session-1',
            profile: profileFixture(),
            connectedAt: DateTime.now(),
            sshService: service,
          ),
          transferQueue: queue,
          peers: peers,
          onOpenTerminal: onOpenTerminal,
          terminalDirectory: terminal == null ? null : () async => terminal!(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _openRowMenu(WidgetTester tester, String name) async {
  final row = find.ancestor(of: find.text(name), matching: find.byType(Row));
  await tester.tap(
    find.descendant(
      of: row.first,
      matching: find.byIcon(PhosphorIconsRegular.dotsThreeVertical),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openFolderMenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('More'));
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.tap(find.byTooltip('Search'));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.descendant(
      of: find.byType(SftpSearchBar),
      matching: find.byType(TextField),
    ),
    text,
  );
  await tester.pumpAndSettle();
}

/// Lets work that reads files of this computer, or runs on an isolate, get
/// done: under the fake clock alone it never does.
Future<void> _settleFiles(WidgetTester tester) async {
  for (var i = 0; i < 25; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// The names on screen from top to bottom.
List<String> _order(WidgetTester tester, List<String> names) =>
    [...names]..sort(
      (a, b) => tester
          .getTopLeft(find.text(a))
          .dy
          .compareTo(tester.getTopLeft(find.text(b)).dy),
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await sftpShowHiddenSetting.load();
    await sftpFavoritesSetting.load();
    await sftpRecentFoldersSetting.load();
    await sftpSortFieldSetting.load();
    await sftpSortDescendingSetting.load();
  });

  FakeSftpTree home() => FakeSftpTree(
    {
      '/home/user': [sftpDir('app'), sftpFile('a.txt'), sftpFile('notes.txt')],
      '/home/user/app': [sftpFile('notes.md'), sftpDir('deep')],
      '/home/user/app/deep': [sftpFile('old-notes.txt')],
    },
    contents: {'/home/user/app/notes.md': '# Hello\n'},
  );

  testWidgets('numbers in names are ordered as numbers', (tester) async {
    await _Harness(
      FakeSftpTree({
        '/home/user': [
          sftpFile('file10.txt'),
          sftpFile('file2.txt'),
          sftpFile('File1.txt'),
        ],
      }),
    ).pump(tester);

    expect(_order(tester, ['file10.txt', 'file2.txt', 'File1.txt']), [
      'File1.txt',
      'file2.txt',
      'file10.txt',
    ]);
  });

  testWidgets('an empty folder says that it is', (tester) async {
    await _Harness(FakeSftpTree({'/home/user': []})).pump(tester);

    expect(find.text('This folder is empty'), findsOneWidget);
  });

  testWidgets('a folder that cannot be read offers another try', (
    tester,
  ) async {
    final h = _Harness(FakeSftpTree({}));
    await h.pump(tester);
    expect(find.text('File or directory not found.'), findsOneWidget);

    h.tree.children['/home/user'] = [sftpFile('back.txt')];
    await _tapText(tester, 'Try again');

    expect(find.text('back.txt'), findsOneWidget);
  });

  group('searching', () {
    testWidgets('narrows the folder down as it is typed', (tester) async {
      final h = _Harness(home());
      await h.pump(tester);
      await _search(tester, 'NOTE');

      expect(find.text('notes.txt'), findsOneWidget);
      expect(find.text('a.txt'), findsNothing);
      expect(h.commands, isEmpty);

      await tester.tap(find.byTooltip('Close search'));
      await tester.pumpAndSettle();
      expect(find.text('a.txt'), findsOneWidget);
    });

    testWidgets('back closes it before it leaves the folder', (tester) async {
      final h = _Harness(home());
      await h.pump(tester);
      await _tapText(tester, 'app');
      await _search(tester, 'deep');
      h.state.goBackHistory();
      await tester.pumpAndSettle();

      expect(find.byType(SftpSearchBar), findsNothing);
      expect(find.text('notes.md'), findsOneWidget);
    });

    testWidgets('looks in the folders below, and goes to what it found', (
      tester,
    ) async {
      final h = _Harness(home(), onCommand: _noShell);
      await h.pump(tester);
      await _search(tester, 'notes');
      await _tapText(tester, 'Search in subfolders');

      expect(find.text('3 found'), findsOneWidget);
      expect(find.text('old-notes.txt'), findsOneWidget);
      expect(find.text('app/deep'), findsOneWidget);

      await _openRowMenu(tester, 'old-notes.txt');
      expect(
        find.text('Rename'),
        findsNothing,
        reason: 'that is done where the file is',
      );
      await _tapText(tester, 'Show in folder');

      expect(find.byType(SftpSearchBar), findsNothing);
      expect(h.sftp.listedPaths.last, '/home/user/app/deep');
      expect(find.text('old-notes.txt'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('the server does the looking where it can', (tester) async {
      final h = _Harness(
        home(),
        onCommand: (command) => command.contains('find')
            ? (exitCode: 0, stdout: './app/notes.md\n', stderr: '')
            : _shell(command),
      );
      await h.pump(tester);
      await _search(tester, 'notes');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('1 found'), findsOneWidget);
      expect(find.text('notes.md'), findsOneWidget);
      expect(h.sftp.listedPaths, isNot(contains('/home/user/app')));
    });

    testWidgets('a found file is read from where it is', (tester) async {
      final h = _Harness(home(), onCommand: _noShell);
      await h.pump(tester);
      await _search(tester, 'notes');
      await _tapText(tester, 'Search in subfolders');
      await _openRowMenu(tester, 'notes.md');
      await tester.tap(find.text('Preview'));
      await _settleFiles(tester);

      expect(find.byType(MarkdownView), findsOneWidget);
      expect(find.textContaining('Hello', findRichText: true), findsOneWidget);
    });

    testWidgets('a link to a folder found below is a folder', (tester) async {
      final tree = home();
      tree.children['/home/user/app']!.add(sftpLink('linked'));
      tree.children['/home/user/app/linked'] = [sftpFile('in.txt')];
      final h = _Harness(tree, onCommand: _noShell);
      await h.pump(tester);
      await _search(tester, 'linke');
      await _tapText(tester, 'Search in subfolders');
      await _openRowMenu(tester, 'linked');

      expect(find.text('Open in editor'), findsNothing);
      expect(find.text('Add to favorites'), findsOneWidget);
    });

    testWidgets('showing one that is right here adds no step back', (
      tester,
    ) async {
      final h = _Harness(home(), onCommand: _noShell);
      await h.pump(tester);
      await _search(tester, 'a.tx');
      await _tapText(tester, 'Search in subfolders');
      await _openRowMenu(tester, 'a.txt');
      await _tapText(tester, 'Show in folder');

      expect(h.state.canGoBackHistory, isFalse);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('on a computer the keys go from the field to the rows', (
      tester,
    ) async {
      final h = _Harness(home(), onCommand: _noShell);
      await h.pump(tester);
      await tester.tap(find.text('a.txt'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'old-notes');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('1 found'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.f6);
      await tester.pumpAndSettle();
      expect(
        find.byType(SftpFolderPicker),
        findsNothing,
        reason: 'moved where it is, not from a list of paths',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(SftpSearchBar), findsNothing);
    }, variant: const TargetPlatformVariant({TargetPlatform.linux}));

    testWidgets('Escape in the field closes it', (tester) async {
      await _Harness(home()).pump(tester);
      await tester.tap(find.byIcon(PhosphorIconsRegular.magnifyingGlass).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'a');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.byType(SftpSearchBar), findsNothing);
    }, variant: const TargetPlatformVariant({TargetPlatform.linux}));

    testWidgets('says when there is nothing', (tester) async {
      final h = _Harness(home(), onCommand: _noShell);
      await h.pump(tester);
      await _search(tester, 'zzz');
      expect(find.text('Nothing here matches "zzz"'), findsOneWidget);
      await _tapText(tester, 'Search in subfolders');

      expect(find.text('Nothing in user matches "zzz"'), findsOneWidget);
    });
  });

  group('favorites', () {
    testWidgets('a starred folder is in the places menu', (tester) async {
      final h = _Harness(home());
      await h.pump(tester);
      await _openRowMenu(tester, 'app');
      await _tapText(tester, 'Add to favorites');

      await tester.tap(find.byTooltip('Locations'));
      await tester.pumpAndSettle();
      await _tapText(tester, '~/app');
      expect(find.text('notes.md'), findsOneWidget);

      await _openFolderMenu(tester);
      await _tapText(tester, 'Remove from favorites');
      expect(sftpFavoritesSetting.value, isEmpty);
    });

    testWidgets('so is one something was done in', (tester) async {
      final h = _Harness(home());
      await h.pump(tester);
      await _tapText(tester, 'app');
      expect(sftpRecentFoldersSetting.value, isEmpty, reason: 'only a look');
      await tester.tap(find.byIcon(PhosphorIconsRegular.plus));
      await tester.pumpAndSettle();
      await _tapText(tester, 'New folder');
      await tester.enterText(find.byType(TextField).last, 'made');
      await _tapText(tester, 'Create');
      await tester.pump(const Duration(seconds: 2));

      expect(sftpFoldersOf(sftpRecentFoldersSetting, profileFixture().id), [
        '/home/user/app',
      ]);
    });
  });

  group('the terminal', () {
    testWidgets('what it changed is on screen when coming back', (
      tester,
    ) async {
      final h = _Harness(home(), terminal: () => '/home/user');
      await h.pump(tester);
      h.tree.children['/home/user']!.add(sftpFile('built.tar'));
      await h.state.followTerminal();
      await tester.pumpAndSettle();

      expect(find.text('built.tar'), findsOneWidget);
    });

    testWidgets('also where it says nothing about its folder', (tester) async {
      final h = _Harness(home());
      await h.pump(tester);
      h.tree.children['/home/user']!.add(sftpFile('built.tar'));
      await h.state.followTerminal();
      await tester.pumpAndSettle();

      expect(find.text('built.tar'), findsOneWidget);
    });

    testWidgets('a selection is left as it was', (tester) async {
      var folder = '/home/user';
      final h = _Harness(home(), terminal: () => folder);
      await h.pump(tester);
      await tester.longPress(find.text('a.txt'));
      await tester.pumpAndSettle();
      folder = '/home/user/app';
      await h.state.followTerminal();
      await tester.pumpAndSettle();

      expect(find.text('1 selected'), findsOneWidget);
      expect(find.text('a.txt'), findsOneWidget);
    });

    testWidgets('a reload that fails says nothing', (tester) async {
      final h = _Harness(home());
      await h.pump(tester);
      h.sftp.nextError = SftpStatusError(SftpStatusCode.failure, 'no');
      await h.state.followTerminal();
      await tester.pumpAndSettle();

      expect(find.text('a.txt'), findsOneWidget);
      expect(find.textContaining('failed'), findsNothing);
    });

    testWidgets('opens in a folder picked here', (tester) async {
      final opened = <String>[];
      final h = _Harness(home(), onOpenTerminal: opened.add);
      await h.pump(tester);
      await _openRowMenu(tester, 'app');
      await _tapText(tester, 'Open terminal here');
      await _openFolderMenu(tester);
      await _tapText(tester, 'Open terminal here');
      await _openRowMenu(tester, 'a.txt');

      expect(opened, ['/home/user/app', '/home/user']);
      expect(find.text('Open terminal here'), findsNothing);
    });
  });

  group('a link to a folder', () {
    FakeSftpTree linked() => FakeSftpTree({
      '/home/user': [sftpLink('current'), sftpFile('a.txt')],
      '/home/user/current': [sftpFile('inside.txt')],
    });

    testWidgets('has the menu of a folder', (tester) async {
      await _Harness(linked(), onOpenTerminal: (_) {}).pump(tester);
      await _openRowMenu(tester, 'current');

      expect(find.text('Open in editor'), findsNothing);
      expect(find.text('Download'), findsOneWidget);
      expect(find.text('Open terminal here'), findsOneWidget);
    });

    testWidgets('only the link is deleted, and it is said', (tester) async {
      final h = _Harness(linked());
      await h.pump(tester);
      await _openRowMenu(tester, 'current');
      await _tapText(tester, 'Delete');
      expect(find.textContaining('What it points to stays'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(h.sftp.removedPaths, ['/home/user/current']);
      expect(h.names('/home/user/current'), ['inside.txt']);
      expect(h.commands, isEmpty);
    });
  });

  group('deleting a folder', () {
    Future<void> deleteApp(WidgetTester tester) async {
      await _openRowMenu(tester, 'app');
      await _tapText(tester, 'Delete');
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pump();
    }

    testWidgets('is a job that can be stopped', (tester) async {
      final h = _Harness(home(), onCommand: _noShell);
      await h.pump(tester);
      h.sftp.gateListing('/home/user/app/deep');
      await deleteApp(tester);
      await tester.pump(const Duration(milliseconds: 100));

      final job = h.queue.running!;
      expect(job.kind, TransferJobKind.delete);
      expect(job.canCancel, isTrue);
      h.queue.cancel(job);
      h.sftp.releaseListing('/home/user/app/deep');
      await tester.pumpAndSettle();

      expect(h.queue.jobs, isEmpty);
      expect(h.names('/home/user'), contains('app'));
      expect(find.text('Cancelled'), findsOneWidget);
    });

    testWidgets('one that failed is tried again from the list', (tester) async {
      final h = _Harness(home(), onCommand: _noShell, client: _StuckClient.new);
      await h.pump(tester);
      (h.sftp as _StuckClient).stuck = '/home/user/app/notes.md';
      await deleteApp(tester);
      await tester.pumpAndSettle();
      final failed = h.queue.jobs.single;
      expect(failed.canRetry, isTrue);

      (h.sftp as _StuckClient).stuck = null;
      h.queue.retry(failed);
      await tester.pumpAndSettle();
      expect(h.names('/home/user'), isNot(contains('app')));
      expect(h.queue.jobs, isEmpty);
    });

    testWidgets('also once the browser is gone', (tester) async {
      final h = _Harness(home(), onCommand: _noShell, client: _StuckClient.new);
      await h.pump(tester);
      (h.sftp as _StuckClient).stuck = '/home/user/app/notes.md';
      await deleteApp(tester);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());

      (h.sftp as _StuckClient).stuck = null;
      h.queue.retry(h.queue.jobs.single);
      await tester.pumpAndSettle();
      expect(h.names('/home/user'), isNot(contains('app')));
    });
  });

  group('uploading over names that are taken', () {
    late Directory temp;
    setUp(() => temp = Directory.systemTemp.createTempSync('upload_test'));
    tearDown(() => temp.deleteSync(recursive: true));

    String local(String name) =>
        (File('${temp.path}/$name')..writeAsStringSync('new $name')).path;

    FakeSftpTree three() => FakeSftpTree(
      {
        '/home/user': [
          for (final name in ['a.txt', 'b.txt', 'c.txt']) sftpFile(name),
        ],
      },
      contents: {
        for (final name in ['a.txt', 'b.txt', 'c.txt'])
          '/home/user/$name': 'old',
      },
    );

    Future<void> upload(WidgetTester tester, _Harness h, String answer) async {
      unawaited(
        h.state.debugUploadDropped([
          for (final name in ['a.txt', 'b.txt', 'c.txt', 'd.txt']) local(name),
        ]),
      );
      await _settleFiles(tester);
      expect(
        find.text('3 of 4 items already exist in /home/user.'),
        findsOneWidget,
      );
      await tester.tap(find.text(answer));
      await _settleFiles(tester);
      expect(h.queue.jobs, isEmpty);
    }

    testWidgets('one question replaces them all', (tester) async {
      final h = _Harness(three());
      await h.pump(tester);
      await upload(tester, h, 'Replace');

      expect(h.tree.contents['/home/user/a.txt'], 'new a.txt');
      expect(h.tree.contents['/home/user/c.txt'], 'new c.txt');
      expect(h.tree.contents['/home/user/d.txt'], 'new d.txt');
    });

    testWidgets('or skips them', (tester) async {
      final h = _Harness(three());
      await h.pump(tester);
      await upload(tester, h, 'Skip');

      expect(h.tree.contents['/home/user/a.txt'], 'old');
      expect(h.tree.contents['/home/user/d.txt'], 'new d.txt');
    });

    testWidgets('or keeps both', (tester) async {
      final h = _Harness(three());
      await h.pump(tester);
      await upload(tester, h, 'Keep both');

      expect(h.tree.contents['/home/user/a.txt'], 'old');
      expect(
        h.tree.contents.values.where((text) => text == 'new a.txt'),
        hasLength(1),
      );
      expect(h.names('/home/user'), hasLength(7));
    });
  });

  testWidgets('a dropped folder that cannot be read says so', (tester) async {
    final temp = Directory.systemTemp.createTempSync('drop_test');
    final closed = Directory('${temp.path}/site/closed')
      ..createSync(recursive: true);
    Process.runSync('chmod', ['000', closed.path]);
    addTearDown(() {
      Process.runSync('chmod', ['755', closed.path]);
      temp.deleteSync(recursive: true);
    });
    final h = _Harness(home());
    await h.pump(tester);
    unawaited(h.state.debugUploadDropped(['${temp.path}/site']));
    await _settleFiles(tester);

    expect(find.text('Could not read this folder.'), findsOneWidget);
    expect(h.names('/home/user'), isNot(contains('site')));
  });

  group('a new file', () {
    Future<void> create(WidgetTester tester, String name) async {
      await tester.tap(find.byIcon(PhosphorIconsRegular.plus));
      await tester.pumpAndSettle();
      await _tapText(tester, 'New file');
      await tester.enterText(find.byType(TextField).last, name);
      await tester.tap(find.text('Create'));
      await _settleFiles(tester);
      await tester.pump(const Duration(seconds: 2));
    }

    testWidgets('opens at once', (tester) async {
      final h = _Harness(home());
      await h.pump(tester);
      await create(tester, 'fresh.sh');

      expect(h.names('/home/user'), contains('fresh.sh'));
      expect(find.byType(SftpEditorScreen), findsOneWidget);
    });

    testWidgets('never takes the place of one that is there', (tester) async {
      final h = _Harness(home());
      await h.pump(tester);
      await create(tester, 'a.txt');

      expect(find.byType(SftpEditorScreen), findsNothing);
      expect(
        find.textContaining('Something with this name is already there.'),
        findsOneWidget,
      );
    });
  });

  group('archives', () {
    testWidgets('unpack into a folder of their own', (tester) async {
      final h = _Harness(
        FakeSftpTree({
          '/home/user': [sftpFile('site.tar.gz'), sftpDir('site')],
          '/home/user/site': [],
        }),
      );
      await h.pump(tester);
      await _openRowMenu(tester, 'site.tar.gz');
      await _tapText(tester, 'Extract');

      expect(h.commands.join('\n'), contains('site.tar.gz'));
      expect(
        h.commands.join('\n'),
        contains('/home/user/site (1)'),
        reason: 'what is in site stays as it is',
      );
      expect(h.names('/home/user'), contains('site (1)'));
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('are made of what is selected', (tester) async {
      final h = _Harness(home());
      await h.pump(tester);
      await tester.longPress(find.text('a.txt'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'app');
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Compress…');
      await tester.tap(find.widgetWithText(FilledButton, 'Compress'));
      await tester.pumpAndSettle();

      final command = h.commands.join('\n');
      expect(command, contains('tar'));
      expect(command, contains('a.txt'));
      expect(command, contains('app'));
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('are not offered where the server runs nothing', (
      tester,
    ) async {
      final h = _Harness(
        FakeSftpTree({
          '/home/user': [sftpFile('site.zip'), sftpDir('app')],
          '/home/user/app': [sftpFile('x')],
        }),
        onCommand: _noShell,
      );
      await h.pump(tester);
      await _openRowMenu(tester, 'app');
      await _tapText(tester, 'Delete');
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      await _openRowMenu(tester, 'site.zip');

      expect(find.text('Extract'), findsNothing);
      expect(find.text('Duplicate'), findsNothing);
      expect(find.text('Copy to…'), findsNothing);
      expect(find.text('Move to…'), findsOneWidget);
    });
  });

  testWidgets('copies to another machine that is connected', (tester) async {
    final other = FakeSftpTree({
      '/home/user': [sftpDir('inbox')],
      '/home/user/inbox': [],
    });
    final h = _Harness(
      FakeSftpTree(
        {
          '/home/user': [sftpFile('a.txt')],
        },
        contents: {'/home/user/a.txt': 'text'},
      ),
      onCommand: _noShell,
      peers: () => [
        SftpPeer(
          id: 'other',
          name: 'Backup box',
          open: () => SftpService(FakeSftpSshClient(FakeSftpClient(other))),
        ),
      ],
    );
    await h.pump(tester);
    await _openRowMenu(tester, 'a.txt');
    await _tapText(tester, 'Copy to…');
    await _tapText(tester, 'This machine');
    await _tapText(tester, 'Backup box');
    await tester.tap(
      find.descendant(
        of: find.byType(SftpFolderPicker),
        matching: find.text('inbox'),
      ),
    );
    await tester.pumpAndSettle();
    await _tapText(tester, 'Copy here');

    expect(other.contents, {'/home/user/inbox/a.txt': 'text'});
    expect(find.text('Copied to Backup box'), findsOneWidget);
    expect(sftpFoldersOf(sftpRecentFoldersSetting, 'other'), [
      '/home/user/inbox',
    ]);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('text too long for the editor opens at its end', (tester) async {
    final h = _Harness(
      FakeSftpTree(
        {
          '/home/user': [sftpFile('big.txt', size: 50 * 1024 * 1024)],
        },
        contents: {'/home/user/big.txt': 'one\ntwo\n'},
      ),
    );
    await h.pump(tester);
    await tester.tap(find.text('big.txt'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(SftpTailScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('disk usage is asked for the folder on screen', (tester) async {
    final h = _Harness(
      FakeSftpTree({
        '/home/user': [sftpFile('a.txt')],
      }),
    );
    await h.pump(tester);
    await _openFolderMenu(tester);
    await _tapText(tester, 'Disk usage');
    final sheet = tester.widget<SftpUsageSheet>(find.byType(SftpUsageSheet));
    expect(sheet.path, '/home/user');
  });
}

/// Will not delete [stuck].
class _StuckClient extends FakeSftpClient {
  _StuckClient(super.tree);

  String? stuck;

  @override
  Future<void> remove(String filename) async {
    if (filename == stuck) {
      throw SftpStatusError(SftpStatusCode.permissionDenied, 'no');
    }
    return super.remove(filename);
  }
}
