import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart' as re;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/models/active_session.dart';
import 'package:termphin/screens/sftp/sftp_editor_screen.dart';
import 'package:termphin/services/settings/editor_settings.dart';
import 'package:termphin/services/sftp/sftp_service.dart';
import 'package:termphin/utils/platform_info.dart';
import 'package:termphin/widgets/sftp/editor_key_row.dart';
import 'package:termphin/widgets/ui/app_sheet.dart';

import '../../support/fixtures.dart';
import '../../support/platform_mocks.dart';
import '../../support/rebuild_counter.dart';
import '../../support/sftp_fakes.dart';
import '../../support/test_app.dart';

const _dir = '/home/user';
const _path = '$_dir/notes.txt';

/// The editor used to rebuild on every keystroke because the chrome that
/// actually depends on the text - one enabled/disabled Save button - worked
/// out whether to rebuild by reading `controller.text`, a copy of the whole
/// file, several times per build. The editor repainting itself is its own
/// business; the screen around it must not rebuild with it.
void main() {
  final t = AppLocale.en.buildSync();

  late FakeSftpTree tree;
  late FakeSftpClient client;
  late SftpService sftp;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    await editorSettings.load();
  });

  /// The load decodes and splits on an isolate (`compute`), which only makes
  /// progress on the real event loop - under the fake clock alone the editor
  /// never appears and `pumpAndSettle` spins on the progress indicator.
  Future<void> settleLoad(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }
    await tester.pumpAndSettle();
  }

  /// Seeds a file and opens the editor on it.
  Future<void> open(
    WidgetTester tester, {
    String content = 'hello\nworld\n',
    int? modifyTime = 1000,
    int lines = 0,
    List<int>? raw,
    VoidCallback? onSaved,
  }) async {
    final text = lines > 0
        ? List.generate(lines, (i) => 'line $i').join('\n')
        : content;
    tree = FakeSftpTree(
      {
        _dir: [
          sftpFile('notes.txt', size: text.length, modifyTime: modifyTime),
        ],
      },
      contents: {_path: text},
    );
    if (raw != null) tree.rawContents[_path] = raw;
    client = FakeSftpClient(tree);
    sftp = SftpService(FakeSftpSshClient(client));
    await sftp.init();

    await pumpTestApp(
      tester,
      SftpEditorScreen(
        session: ActiveSessionView(
          id: 'session-1',
          profile: profileFixture(),
          connectedAt: DateTime.now(),
        ),
        fileItem: sftpFile('notes.txt', size: text.length),
        path: _path,
        sftp: sftp,
        onSaved: onSaved,
      ),
    );
    await settleLoad(tester);
  }

  String editorText(WidgetTester tester) =>
      tester.widget<re.CodeEditor>(find.byType(re.CodeEditor)).controller!.text;

  void type(WidgetTester tester, String text) {
    tester.widget<re.CodeEditor>(find.byType(re.CodeEditor)).controller!.text =
        text;
  }

  IconButton saveButton(WidgetTester tester) => tester.widget<IconButton>(
    find.ancestor(
      of: find.byTooltip(t.common.save),
      matching: find.byType(IconButton),
    ),
  );

  /// Plain pumps rather than `pumpAndSettle`: while the save is in flight the
  /// button is a spinner, and a conflict dialog holds it there for as long as
  /// the question is unanswered - nothing settles until it is.
  Future<void> tapSave(WidgetTester tester) async {
    await tester.tap(find.byTooltip(t.common.save));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// The system back gesture. There is no back button to tap - the editor is
  /// pumped as the root route - and it is the same path either way: both go
  /// through the screen's PopScope.
  Future<void> pressBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  group('opening a file', () {
    testWidgets('shows what is on the server', (tester) async {
      await open(tester, content: 'alpha\nbeta');
      expect(editorText(tester), 'alpha\nbeta');
    });

    testWidgets('refuses a file too large to edit rather than loading it', (
      tester,
    ) async {
      tree = FakeSftpTree({
        _dir: [sftpFile('notes.txt', size: 200 * 1024 * 1024)],
      });
      client = FakeSftpClient(tree);
      sftp = SftpService(FakeSftpSshClient(client));
      await sftp.init();

      await pumpTestApp(
        tester,
        SftpEditorScreen(
          session: ActiveSessionView(
            id: 'session-1',
            profile: profileFixture(),
            connectedAt: DateTime.now(),
          ),
          fileItem: sftpFile('notes.txt', size: 200 * 1024 * 1024),
          path: _path,
          sftp: sftp,
        ),
      );
      await settleLoad(tester);

      expect(find.byType(re.CodeEditor), findsNothing);
      expect(
        find.textContaining('too large', findRichText: true),
        findsWidgets,
      );
    });
  });

  group('a file from elsewhere', () {
    testWidgets('Windows line breaks are no change, and are kept', (
      tester,
    ) async {
      await open(tester, content: 'one\r\ntwo\r\n');
      expect(saveButton(tester).onPressed, isNull);

      type(tester, 'one\ntwo\nthree\n');
      await tester.pumpAndSettle();
      await tapSave(tester);
      expect(tree.contents[_path], 'one\r\ntwo\r\nthree\r\n');
      await tester.pumpAndSettle();
      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('Windows line breaks are kept in a large file', (tester) async {
      final lines = List.generate(2500, (i) => 'line $i');
      await open(tester, content: lines.join('\r\n'));
      expect(saveButton(tester).onPressed, isNull);

      type(tester, editorText(tester).replaceFirst('line 0', 'first'));
      await tester.pumpAndSettle();
      await tapSave(tester);
      expect(tree.contents[_path], ['first', ...lines.skip(1)].join('\r\n'));
    });

    testWidgets('another encoding opens read-only and says why', (
      tester,
    ) async {
      await open(tester, raw: [0x63, 0x61, 0x66, 0xE9]);
      expect(find.text(t.editor.notUtf8), findsOneWidget);
      expect(editorText(tester), startsWith('caf'));
      expect(
        tester.widget<re.CodeEditor>(find.byType(re.CodeEditor)).readOnly,
        isTrue,
      );
      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('UTF-8 text says nothing', (tester) async {
      await open(tester, content: 'zażółć');
      expect(find.text(t.editor.notUtf8), findsNothing);
    });
  });

  group('saving', () {
    testWidgets('writes the edited text back to the server', (tester) async {
      await open(tester, content: 'before');
      type(tester, 'after');
      await tester.pumpAndSettle();

      await tapSave(tester);
      expect(tree.contents[_path], 'after');
      expect(find.text(t.editor.savedSuccess), findsOneWidget);
    });

    testWidgets('tells the file list, so it shows the new size and date', (
      tester,
    ) async {
      var saved = 0;
      await open(tester, content: 'before', onSaved: () => saved++);
      type(tester, 'after');
      await tester.pumpAndSettle();

      await tapSave(tester);

      expect(saved, 1);
    });

    testWidgets('is not offered while nothing has been changed', (
      tester,
    ) async {
      await open(tester, content: 'unchanged');
      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('leaves no temp file behind', (tester) async {
      await open(tester, content: 'before');
      type(tester, 'after');
      await tester.pumpAndSettle();
      await tapSave(tester);

      expect(tree.contents.keys.where((k) => k.contains('.tmp')), isEmpty);
      expect(
        tree.children[_dir]!.where((e) => e.filename.contains('.tmp')),
        isEmpty,
      );
    });
  });

  group('a file that changed on the server while it was open', () {
    /// Simulates someone else writing to the file in the meantime. The
    /// editor re-stats after its own save, so that write must not read as a
    /// conflict on the next one; a server that reports no modify time at all
    /// gives it nothing to compare against, so it is not treated as one
    /// either. Refusing the overwrite is a data-loss guard: a save that was
    /// cancelled must not have written.
    Future<void> editAndTouch(WidgetTester tester) async {
      await open(tester, content: 'mine', modifyTime: 1000);
      type(tester, 'my edit');
      await tester.pumpAndSettle();
      tree.children[_dir] = [sftpFile('notes.txt', size: 6, modifyTime: 2000)];
      tree.contents[_path] = 'theirs';
    }

    testWidgets('asks before overwriting', (tester) async {
      await editAndTouch(tester);
      await tapSave(tester);

      expect(find.text(t.editor.modifiedRemotelyTitle), findsOneWidget);
      expect(find.text(t.editor.modifiedRemotelyBody), findsOneWidget);
    });

    testWidgets('cancelling keeps their version, not mine', (tester) async {
      await editAndTouch(tester);
      await tapSave(tester);

      await tester.tap(find.text(t.common.cancel));
      await tester.pumpAndSettle();

      expect(tree.contents[_path], 'theirs');
      expect(find.text(t.editor.savedSuccess), findsNothing);
    });

    testWidgets('save anyway overwrites, as it says', (tester) async {
      await editAndTouch(tester);
      await tapSave(tester);

      await tester.tap(find.text(t.editor.saveAnyway));
      await tester.pumpAndSettle();

      expect(tree.contents[_path], 'my edit');
      expect(find.text(t.editor.savedSuccess), findsOneWidget);
    });

    testWidgets('does not ask again for the version it just wrote', (
      tester,
    ) async {
      await open(tester, content: 'one');
      type(tester, 'two');
      await tester.pumpAndSettle();
      client.nextMtime = 5000;
      await tapSave(tester);
      expect(find.text(t.editor.modifiedRemotelyTitle), findsNothing);

      type(tester, 'three');
      await tester.pumpAndSettle();
      await tapSave(tester);

      expect(find.text(t.editor.modifiedRemotelyTitle), findsNothing);
      expect(tree.contents[_path], 'three');
    });

    testWidgets('does not ask when the server reports no modify time', (
      tester,
    ) async {
      await open(tester, content: 'one', modifyTime: null);
      type(tester, 'two');
      await tester.pumpAndSettle();
      await tapSave(tester);

      expect(find.text(t.editor.modifiedRemotelyTitle), findsNothing);
      expect(tree.contents[_path], 'two');
    });
  });

  group('from the keyboard', () {
    Future<void> pressCtrl(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    testWidgets('Ctrl+S saves, as the Save button does', (tester) async {
      await open(tester, content: 'before');
      await tester.tap(find.byType(re.CodeEditor));
      type(tester, 'after');
      await tester.pumpAndSettle();
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(
        focused.findAncestorWidgetOfExactType<re.CodeEditor>(),
        isNotNull,
        reason: 'the keys come from inside the editor, as they do in use',
      );

      await pressCtrl(tester, LogicalKeyboardKey.keyS);

      expect(tree.contents[_path], 'after');
    }, variant: const TargetPlatformVariant({TargetPlatform.linux}));

    testWidgets('Escape leaves, asking first about unsaved changes', (
      tester,
    ) async {
      await open(tester, content: 'before');
      await tester.tap(find.byType(re.CodeEditor));
      type(tester, 'after');
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text(t.editor.unsavedTitle), findsOneWidget);
    });
  });

  group('leaving with unsaved changes', () {
    testWidgets('asks before discarding them', (tester) async {
      await open(tester, content: 'before');
      type(tester, 'after');
      await tester.pumpAndSettle();

      await pressBack(tester);

      expect(find.text(t.editor.unsavedTitle), findsOneWidget);
      expect(find.text(t.editor.discardConfirm), findsOneWidget);
    });

    testWidgets('cancelling stays on the file with the edit intact', (
      tester,
    ) async {
      await open(tester, content: 'before');
      type(tester, 'after');
      await tester.pumpAndSettle();

      await pressBack(tester);
      await tester.tap(find.text(t.common.cancel));
      await tester.pumpAndSettle();

      expect(find.byType(re.CodeEditor), findsOneWidget);
      expect(editorText(tester), 'after');
    });

    testWidgets('leaves straight away when nothing was changed', (
      tester,
    ) async {
      await open(tester, content: 'untouched');
      await pressBack(tester);
      expect(find.text(t.editor.unsavedTitle), findsNothing);
    });
  });

  group('a long file', () {
    testWidgets('opens whole, so nothing is left out of undo or search', (
      tester,
    ) async {
      await open(tester, lines: 2500);
      expect(editorText(tester).split('\n'), hasLength(2500));
    });

    testWidgets('scrolling, undoing and saving keeps every line', (
      tester,
    ) async {
      await open(tester, lines: 2500);
      final editor = tester.widget<re.CodeEditor>(find.byType(re.CodeEditor));
      final ctrl = editor.controller!;
      final scroller = editor.scrollController!.verticalScroller;
      scroller.jumpTo(scroller.position.maxScrollExtent);
      await tester.pumpAndSettle();
      scroller.jumpTo(scroller.position.maxScrollExtent);
      await tester.pumpAndSettle();

      ctrl.selection = re.CodeLineSelection.collapsed(
        index: ctrl.codeLines.length - 1,
        offset: 0,
      );
      ctrl.replaceSelection('x');
      await tester.pumpAndSettle();
      while (ctrl.canUndo) {
        ctrl.undo();
      }
      await tester.pumpAndSettle();
      ctrl.replaceSelection('y');
      await tester.pumpAndSettle();
      await tapSave(tester);

      final saved = tree.contents[_path]!.split('\n');
      expect(saved, hasLength(2500));
      expect(saved.last, contains('line 2499'));
    });

    testWidgets('the caret stays where it was while scrolling to the end', (
      tester,
    ) async {
      await open(tester, lines: 2500);
      final editor = tester.widget<re.CodeEditor>(find.byType(re.CodeEditor));
      final ctrl = editor.controller!;
      ctrl.selection = const re.CodeLineSelection.collapsed(
        index: 900,
        offset: 2,
      );
      final scroller = editor.scrollController!.verticalScroller;
      scroller.jumpTo(scroller.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(ctrl.selection.baseIndex, 900);
    });
  });

  testWidgets('on a computer the text has the keyboard once open', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await open(tester);
      final editor = tester.widget<re.CodeEditor>(find.byType(re.CodeEditor));
      expect(editor.focusNode!.hasFocus, isTrue);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  group('editing does not repaint the screen', () {
    testWidgets('once the file is already modified', (tester) async {
      await open(tester, content: 'before');
      type(tester, 'after');
      await tester.pumpAndSettle();

      final rebuilds = await recordRebuilds(tester, () async {
        type(tester, 'after more');
        await tester.pump();
      });

      await tester.pumpAndSettle();

      expect(rebuilt(rebuilds, 'CodeEditor'), isFalse);
      expect(rebuilt(rebuilds, 'Scaffold'), isFalse);
    });

    testWidgets('when only the caret moved', (tester) async {
      await open(tester, content: 'alpha\nbeta');
      final controller = tester
          .widget<re.CodeEditor>(find.byType(re.CodeEditor))
          .controller!;

      final rebuilds = await recordRebuilds(tester, () async {
        controller.selection = const re.CodeLineSelection.collapsed(
          index: 1,
          offset: 2,
        );
        await tester.pump();
      });
      await tester.pumpAndSettle();

      expect(rebuilt(rebuilds, 'CodeEditor'), isFalse);
      expect(rebuilt(rebuilds, 'Scaffold'), isFalse);
    });

    testWidgets('but the first edit does enable Save', (tester) async {
      await open(tester, content: 'before');
      type(tester, 'after');
      await tester.pumpAndSettle();

      expect(saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('and saving disables it again', (tester) async {
      await open(tester, content: 'before');
      type(tester, 'after');
      await tester.pumpAndSettle();

      await tapSave(tester);

      expect(saveButton(tester).onPressed, isNull);
    });
  });

  group('display settings', () {
    double fontSize(WidgetTester tester) => tester
        .widget<re.CodeEditor>(find.byType(re.CodeEditor))
        .style!
        .fontSize!;

    testWidgets('line numbers follow the setting', (tester) async {
      await open(tester);
      expect(find.byType(re.DefaultCodeLineNumber), findsWidgets);

      await editorSettings.lineNumbers.set(false);
      await tester.pumpAndSettle();

      expect(find.byType(re.DefaultCodeLineNumber), findsNothing);
    });

    testWidgets('a pinch changes the size and keeps it', (tester) async {
      await open(tester);
      expect(fontSize(tester), 13);

      final centre = tester.getCenter(find.byType(re.CodeEditor));
      final a = await tester.startGesture(centre - const Offset(40, 0));
      final b = await tester.startGesture(
        centre + const Offset(40, 0),
        pointer: 2,
      );
      await b.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(fontSize(tester), 19.5);

      await a.up();
      await b.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(editorSettings.fontSize.value, 19.5);
    });

    testWidgets('line height and tab width come from the settings', (
      tester,
    ) async {
      await editorSettings.lineHeight.set(1.8);
      await editorSettings.tabWidth.set(4);
      await open(tester);

      final editor = tester.widget<re.CodeEditor>(find.byType(re.CodeEditor));
      expect(editor.style!.fontHeight, 1.8);
      expect(editor.controller!.options.indentSize, 4);
    });

    testWidgets('wrapping in the menu is the same setting', (tester) async {
      await open(tester);
      expect(editorSettings.wordWrap.value, isTrue);

      await tester.tap(find.byTooltip(t.editor.more));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.editor.wordWrap));
      await tester.pumpAndSettle();

      expect(editorSettings.wordWrap.value, isFalse);
      expect(
        tester.widget<re.CodeEditor>(find.byType(re.CodeEditor)).wordWrap,
        isFalse,
      );
    });
  });

  group('find and replace', () {
    /// Matches are found on re_editor's own isolate, which only runs on the
    /// real event loop.
    Future<void> settleFind(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump();
      }
    }

    Future<void> search(WidgetTester tester, String pattern) async {
      await tester.tap(find.byTooltip(t.editor.find));
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextField, t.editor.findHint),
        pattern,
      );
      await settleFind(tester);
    }

    testWidgets('counts the matches and steps through them', (tester) async {
      await open(tester, content: 'alpha\nbeta\nalpha');
      await search(tester, 'alpha');

      expect(find.text('1/2'), findsOneWidget);
      await tester.tap(find.byTooltip(t.editor.nextMatch));
      await settleFind(tester);
      expect(find.text('2/2'), findsOneWidget);
    });

    testWidgets('says when there is nothing to find', (tester) async {
      await open(tester, content: 'alpha\nbeta');
      await search(tester, 'zeta');

      expect(find.text(t.editor.noMatches), findsOneWidget);
    });

    testWidgets('replace all rewrites every match', (tester) async {
      await open(tester, content: 'alpha\nbeta\nalpha');
      await search(tester, 'alpha');

      await tester.tap(find.byTooltip(t.editor.replace));
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextField, t.editor.replaceHint),
        'gamma',
      );
      await tester.pump();
      await tester.tap(find.text(t.editor.replaceAll));
      await settleFind(tester);

      expect(editorText(tester), 'gamma\nbeta\ngamma');
    });
  });

  testWidgets('holding a word offers copy and paste, and copy copies it', (
    tester,
  ) async {
    final clipboard = ClipboardMock()..install();
    addTearDown(clipboard.uninstall);
    await open(tester, content: 'hello world');

    await tester.longPressAt(
      tester.getTopLeft(find.byType(re.CodeEditor)) + const Offset(60, 20),
    );
    await tester.pumpAndSettle();

    final labels = MaterialLocalizations.of(
      tester.element(find.byType(re.CodeEditor)),
    );
    expect(find.text(labels.copyButtonLabel), findsOneWidget);
    expect(find.text(labels.pasteButtonLabel), findsOneWidget);

    await tester.tap(find.text(labels.copyButtonLabel));
    await tester.pumpAndSettle();
    expect(clipboard.text, isNotEmpty);
    expect('hello world', contains(clipboard.text!));
    expect(find.text(labels.copyButtonLabel), findsNothing);
  });

  group('as root', () {
    late _RootOnly root;

    Future<void> openLocked(
      WidgetTester tester, {
      bool readable = true,
      String? password,
    }) async {
      tree = FakeSftpTree(
        {
          _dir: [sftpFile('notes.txt')],
        },
        contents: {_path: 'old'},
      );
      root = _RootOnly(
        FakeSftpClient(tree),
        readable: readable,
        password: password,
      );
      await pumpTestApp(
        tester,
        SftpEditorScreen(
          session: ActiveSessionView(
            id: 'session-1',
            profile: profileFixture(),
            connectedAt: DateTime.now(),
          ),
          fileItem: sftpFile('notes.txt'),
          path: _path,
          sftp: root,
        ),
      );
      await settleLoad(tester);
    }

    Future<void> press(WidgetTester tester, String label) async {
      await tester.tap(find.text(label));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    testWidgets('saves a file this account may not change, once agreed', (
      tester,
    ) async {
      await openLocked(tester);
      type(tester, 'new');
      await tester.pump();
      await tapSave(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(root.saved, isEmpty);
      await press(tester, t.editor.root.save);

      expect(root.saved, ['new']);
      expect(find.text(t.editor.root.badge), findsOneWidget);

      type(tester, 'newer');
      await tester.pump();
      await tapSave(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(root.saved, ['new', 'newer'], reason: 'asked once, not again');
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('leaves it alone when not', (tester) async {
      await openLocked(tester);
      type(tester, 'new');
      await tester.pump();
      await tapSave(tester);
      await tester.pump(const Duration(milliseconds: 300));
      await press(tester, t.common.cancel);

      expect(root.saved, isEmpty);
      expect(editorText(tester), 'new');
      expect(saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('asks for the password until it is right, and keeps it', (
      tester,
    ) async {
      await openLocked(tester, password: 'secret');
      type(tester, 'new');
      await tester.pump();
      await tapSave(tester);
      await tester.pump(const Duration(milliseconds: 300));
      await press(tester, t.editor.root.save);
      expect(find.text(t.editor.root.passwordTitle), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'wrong');
      await press(tester, t.keyboardInteractive.submit);
      expect(find.text(t.editor.root.passwordWrong), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'secret');
      await press(tester, t.keyboardInteractive.submit);
      expect(root.saved, ['new']);

      type(tester, 'newer');
      await tester.pump();
      await tapSave(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(root.saved, ['new', 'newer']);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('opens a file this account may not read', (tester) async {
      await openLocked(tester, readable: false);
      expect(find.byType(re.CodeEditor), findsNothing);
      await tester.tap(find.text(t.editor.root.open));
      await settleLoad(tester);

      expect(editorText(tester), 'as root');
      expect(find.text(t.editor.root.badge), findsOneWidget);
    });
  });

  testWidgets('opens as root with a password that was asked for', (
    tester,
  ) async {
    tree = FakeSftpTree({
      _dir: [sftpFile('notes.txt')],
    });
    await pumpTestApp(
      tester,
      SftpEditorScreen(
        session: ActiveSessionView(
          id: 'session-1',
          profile: profileFixture(),
          connectedAt: DateTime.now(),
        ),
        fileItem: sftpFile('notes.txt'),
        path: _path,
        sftp: _RootOnly(
          FakeSftpClient(tree),
          readable: false,
          password: 'secret',
        ),
      ),
    );
    await settleLoad(tester);
    await tester.tap(find.text(t.editor.root.open));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.enterText(find.byType(TextField).last, 'secret');
    await tester.tap(find.text(t.keyboardInteractive.submit));
    await settleLoad(tester);

    expect(editorText(tester), 'as root');
  });

  testWidgets('goes to a line, and no further than the last', (tester) async {
    await open(tester, lines: 300);
    Future<int> go(String line) async {
      await tester.tap(find.byTooltip(t.editor.more));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.editor.goToLine));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, line);
      await tester.tap(find.text(t.editor.go));
      await tester.pumpAndSettle();
      return tester
          .widget<re.CodeEditor>(find.byType(re.CodeEditor))
          .controller!
          .selection
          .extentIndex;
    }

    expect(await go('120'), 119);
    expect(await go('9999'), 299);
    expect(await go('0'), 0);
  });

  testWidgets('a file that is too long offers its end', (tester) async {
    tree = FakeSftpTree(
      {
        _dir: [sftpFile('notes.txt', size: 200 * 1024 * 1024)],
      },
      contents: {_path: 'last line\n'},
    );
    var asked = 0;
    await pumpTestApp(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => pushAppWindow<void>(
            context,
            builder: (_) => SftpEditorScreen(
              session: ActiveSessionView(
                id: 'session-1',
                profile: profileFixture(),
                connectedAt: DateTime.now(),
              ),
              fileItem: sftpFile('notes.txt'),
              path: _path,
              sftp: SftpService(FakeSftpSshClient(FakeSftpClient(tree))),
              onShowEnd: () => asked++,
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settleLoad(tester);
    await tester.tap(find.text(t.sftp.showEnd));
    await tester.pumpAndSettle();

    expect(asked, 1);
    expect(find.byType(SftpEditorScreen), findsNothing);
  });

  testWidgets(
    'a phone has the keys, a computer has its own',
    (tester) async {
      await open(tester);
      expect(
        find.byType(EditorKeyRow),
        isDesktopPlatform ? findsNothing : findsOneWidget,
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.linux,
    }),
  );

  testWidgets('a key of the row leaves the keyboard up', (tester) async {
    await open(tester);
    final editor = tester.widget<re.CodeEditor>(find.byType(re.CodeEditor));
    editor.focusNode!.requestFocus();
    await tester.pump();
    await tester.tap(find.text('TAB'));
    await tester.pump(const Duration(milliseconds: 50));

    expect(editor.focusNode!.hasFocus, isTrue);
    editor.focusNode!.unfocus();
    await tester.pump(const Duration(seconds: 1));
  });
}

/// A server whose file this account may look at but not touch. Root may, with
/// [password] when there is one.
class _RootOnly extends SftpService {
  _RootOnly(FakeSftpClient client, {required this.readable, this.password})
    : super(FakeSftpSshClient(client));

  final bool readable;
  final String? password;
  final saved = <String>[];

  void _check(String? given) {
    if (password == null || given == password) return;
    throw RootRefused(
      given == null ? RootRefusal.needsPassword : RootRefusal.wrongPassword,
    );
  }

  @override
  Future<Uint8List> readFileBytes(String path) async => readable
      ? Uint8List.fromList('old'.codeUnits)
      : throw Exception('sftp.errors.permissionDenied');

  @override
  Future<void> writeStringToFile(String path, String content) async =>
      throw Exception('sftp.errors.permissionDenied');

  @override
  Future<Uint8List> readAsRoot(String path, {String? password}) async {
    _check(password);
    return Uint8List.fromList('as root'.codeUnits);
  }

  @override
  Future<void> writeAsRoot(
    String path,
    String content, {
    String? password,
    int? size,
  }) async {
    _check(password);
    saved.add(content);
  }
}
