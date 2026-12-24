import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/providers/profiles_provider.dart';
import 'package:termphin/providers/ssh_session_manager_provider.dart';
import 'package:termphin/screens/terminal/terminal_screen.dart';
import 'package:termphin/services/completion/command_completion.dart';
import 'package:termphin/services/completion/command_specs.dart';
import 'package:termphin/services/completion/remote_completion.dart';
import 'package:termphin/services/settings/app_settings.dart';
import 'package:termphin/services/ssh/ssh_session_manager.dart';
import 'package:termphin/services/terminal/front_program.dart';
import 'package:termphin/widgets/terminal/command_suggestion_popup.dart';
import 'package:termphin/widgets/terminal/session_view.dart';
import 'package:termphin/widgets/terminal/special_keys_toolbar.dart';

import '../../support/fakes.dart';
import '../../support/fixtures.dart';
import '../../support/ssh_fakes.dart';
import '../../support/test_app.dart';

const _prompt = 'me@web:~\$ ';

/// The regular phone keyboard while an AI agent has the terminal, and the
/// plain one everywhere else, switched by the program the agent master
/// names.
void main() {
  late FakeSshBackend backend;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    await loadAppSettings();
    HostCompletionCache.clear();
    final specs = await CommandSpecs.load();
    expect(specs.knows('docker'), isTrue, reason: 'the bundled specs');
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// A session at a prompt, on a host with a little history. The specs were
  /// read outside the test's fake time, so they reach the session only once
  /// the real event loop has had a turn.
  Future<void> open(WidgetTester tester) async {
    final profile = profileFixture();
    backend = FakeSshBackend()
      ..execAnswer = (command) => command == probeCommand()
          ? Uint8List.fromList(
              utf8.encode(
                '@@termphin:shell bash\n@@termphin:has bash\n'
                '@@termphin:history .bash_history\n'
                'git pull\ndocker compose up -d\n'
                '@@termphin:commands\ndocker\ngit\n',
              ),
            )
          : Uint8List(0);
    final manager = SshSessionManager.test(
      remoteAgentService: FakeRemoteAgentService(backend),
      serviceFactory: backend.createService,
    );
    final container = ProviderContainer.test(
      overrides: [
        sshSessionManagerProvider.overrideWithValue(manager),
        profileStorageProvider.overrideWithValue(FakeProfileStorage([profile])),
      ],
    );
    addTearDown(manager.dispose);
    container.read(profilesProvider);
    await container.read(profilesProvider.notifier).loadProfiles();
    await pumpTestApp(
      tester,
      TerminalScreen(initialSessionId: 'session-1', initialProfile: profile),
      container: container,
    );
    await backend.connectCalled.future;
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    backend.latestService.emit(utf8.encode(_prompt));
    await settle(tester);
  }

  /// Types [text] as the soft keyboard would, and echoes it.
  Future<void> type(WidgetTester tester, String text) async {
    final toolbar = tester.widget<SpecialKeysToolbar>(
      find.byType(SpecialKeysToolbar),
    );
    toolbar.onKey(Uint8List.fromList(utf8.encode(text)));
    await tester.pump();
    backend.latestService.emit(utf8.encode(text));
    await settle(tester);
  }

  String written() => [
    for (final call in backend.calls)
      if (call.method == 'write')
        utf8.decode((call.arguments as Map)['data'] as Uint8List),
  ].join();

  Future<void> inFront(WidgetTester tester, String program) async {
    backend.latestService.emit(
      utf8.encode('\x1b]5387;termphin-program;$program\x07'),
    );
    await settle(tester);
  }

  void keyboard(WidgetTester tester, String text) =>
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: '  $text',
          selection: TextSelection.collapsed(offset: text.length + 2),
        ),
      );

  Future<void> openKeyboard(WidgetTester tester) async {
    tester.state<SessionViewState>(find.byType(SessionView)).focusTerminal();
    await tester.pump();
  }

  bool suggests(WidgetTester tester) =>
      tester.testTextInput.setClientArgs!['enableSuggestions'] as bool;

  testWidgets('comes with an agent and goes with it', (tester) async {
    await open(tester);
    await openKeyboard(tester);
    expect(suggests(tester), isFalse);

    await inFront(tester, 'claude');
    expect(suggests(tester), isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await inFront(tester, 'vim');
    expect(suggests(tester), isFalse);
    await inFront(tester, 'codex resume');
    expect(suggests(tester), isTrue);
    await inFront(tester, 'ssh web');
    expect(suggests(tester), isFalse);
    await inFront(tester, 'claude-code;agent');
    expect(suggests(tester), isTrue);
    await inFront(tester, '');
    expect(suggests(tester), isFalse);
  });

  testWidgets('stays plain at a password prompt and with the setting off', (
    tester,
  ) async {
    await open(tester);
    await openKeyboard(tester);
    await inFront(tester, 'claude');
    backend.latestService.emit(utf8.encode('\r\nPassword: '));
    await settle(tester);
    expect(suggests(tester), isFalse);
    backend.latestService.emit(utf8.encode('\r\n> '));
    await settle(tester);
    expect(suggests(tester), isTrue);

    await agentKeyboardSetting.set(false);
    await tester.pump();
    expect(suggests(tester), isFalse);
  });

  testWidgets('a correction reaches the agent, but not across another key', (
    tester,
  ) async {
    await open(tester);
    await openKeyboard(tester);
    await inFront(tester, 'claude');
    keyboard(tester, 'teh');
    keyboard(tester, 'the ');
    expect(written(), 'teh\x7f\x7fhe ');

    tester
        .widget<SpecialKeysToolbar>(find.byType(SpecialKeysToolbar))
        .onKey(Uint8List.fromList([0x09]));
    expect(tester.testTextInput.editingState!['text'], '  ');
    await tester.pump(const Duration(seconds: 1));
    keyboard(tester, 'x');
    expect(written(), 'teh\x7f\x7fhe \tx');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a letter typed with Ctrl held is no text to correct', (
    tester,
  ) async {
    await open(tester);
    await openKeyboard(tester);
    await inFront(tester, 'claude');
    tester.state<SessionViewState>(find.byType(SessionView)).ctrlMode.value =
        CtrlMode.oneshot;
    keyboard(tester, 'c');
    expect(written(), '\x03');
    expect(tester.testTextInput.editingState!['text'], '  ');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('no shell commands are offered to an agent', (tester) async {
    await open(tester);
    await inFront(tester, 'claude');
    await type(tester, 'docker compose ');
    expect(find.byType(CommandSuggestionPopup), findsNothing);
  });
}
