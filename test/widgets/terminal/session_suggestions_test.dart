import 'dart:convert';
import 'dart:typed_data';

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
import 'package:termphin/widgets/terminal/command_suggestion_popup.dart';
import 'package:termphin/widgets/terminal/special_keys_toolbar.dart';

import '../../support/fakes.dart';
import '../../support/fixtures.dart';
import '../../support/ssh_fakes.dart';
import '../../support/test_app.dart';

const _prompt = 'me@web:~\$ ';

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

  List<CommandSuggestion> offered(WidgetTester tester) => tester
      .widget<CommandSuggestionPopup>(find.byType(CommandSuggestionPopup))
      .suggestions;

  testWidgets('a session offers history first, then the bundled specs', (
    tester,
  ) async {
    await open(tester);
    expect(find.byType(CommandSuggestionPopup), findsNothing);

    await type(tester, 'docker compose ');

    final labels = [for (final s in offered(tester)) s.label];
    expect(labels.first, 'docker compose up -d');
    expect(labels, containsAll(['up', 'down', 'logs']));
    expect(
      offered(tester).firstWhere((s) => s.label == 'logs').about,
      isNotNull,
    );
  });

  testWidgets('taking one types the rest and does not run it', (tester) async {
    await open(tester);
    await type(tester, 'docker compose ');
    tester
        .widget<CommandSuggestionPopup>(find.byType(CommandSuggestionPopup))
        .onAccept(offered(tester).first);
    await settle(tester);

    expect(written(), 'docker compose up -d');
    expect(find.byType(CommandSuggestionPopup), findsNothing);
  });
}
