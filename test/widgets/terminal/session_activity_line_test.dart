import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:termphin/providers/anonymize_provider.dart';
import 'package:termphin/providers/live_presence_provider.dart';
import 'package:termphin/services/realtime/presence_state.dart';
import 'package:termphin/widgets/terminal/session_activity_line.dart';

import '../../support/test_app.dart';

class _FixedPresence extends LivePresenceNotifier {
  _FixedPresence(this.value);

  final Map<String, ServerPresence> value;

  @override
  Map<String, ServerPresence> build() => value;
}

class _Anonymize extends AnonymizeNotifier {
  _Anonymize(this.value);

  final bool value;

  @override
  bool build() => value;
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    SessionActivity? activity, {
    bool anonymize = false,
    bool restorable = false,
  }) async {
    final container = ProviderContainer(
      overrides: [
        livePresenceProvider.overrideWith(
          () => _FixedPresence({
            'profile-a': ServerPresence(
              keyId: 'k',
              online: true,
              at: DateTime(2026),
              sessions: [
                PresenceSession(
                  name: 'main',
                  createdAt: DateTime(2026),
                  clients: 0,
                  activity: activity,
                  restorable: restorable,
                ),
              ],
            ),
          }),
        ),
        anonymizeProvider.overrideWith(() => _Anonymize(anonymize)),
      ],
    );
    addTearDown(container.dispose);
    await pumpTestApp(
      tester,
      const Scaffold(
        body: SessionActivityLine(profileId: 'profile-a', muxName: 'main'),
      ),
      container: container,
    );
  }

  testWidgets('a working session names its program', (tester) async {
    await pump(
      tester,
      const SessionActivity(
        state: SessionActivityState.working,
        command: 'npm run build',
      ),
    );
    expect(find.text('npm run build · Working'), findsOneWidget);
  });

  testWidgets('a waiting session stands out', (tester) async {
    await pump(
      tester,
      const SessionActivity(
        state: SessionActivityState.waiting,
        command: 'claude',
      ),
    );
    final text = tester.widget<Text>(find.text('claude · Waiting for you'));
    expect(text.style?.fontWeight, FontWeight.w600);
  });

  testWidgets('idle, unknown or unnamed', (tester) async {
    await pump(tester, const SessionActivity(state: SessionActivityState.idle));
    expect(find.byKey(const ValueKey('sessionActivity')), findsNothing);
    await pump(tester, null);
    expect(find.byKey(const ValueKey('sessionActivity')), findsNothing);
    await pump(
      tester,
      const SessionActivity(state: SessionActivityState.running),
    );
    expect(find.text('Running'), findsOneWidget);
  });

  testWidgets('a session a reboot stopped says it restores', (tester) async {
    await pump(tester, null, restorable: true);
    expect(find.text('Restores when opened'), findsOneWidget);
  });

  testWidgets('anonymized, only the state shows', (tester) async {
    await pump(
      tester,
      const SessionActivity(
        state: SessionActivityState.working,
        command: 'ssh prod-db',
      ),
      anonymize: true,
    );
    expect(find.text('Working'), findsOneWidget);
    expect(find.textContaining('prod-db'), findsNothing);
  });

  testWidgets('a program blocked on the user says what it needs', (
    tester,
  ) async {
    await pump(
      tester,
      const SessionActivity(
        state: SessionActivityState.waiting,
        command: 'claude',
        program: ProgramStatus(
          state: ProgramState.blocked,
          block: ProgramBlock.permission,
          app: 'claude-code',
          message: 'approve Bash: npm test',
        ),
      ),
    );
    expect(find.text('Claude needs your permission'), findsOneWidget);
    expect(find.text('approve Bash: npm test'), findsOneWidget);
  });

  testWidgets('a program\'s own words stay hidden with names hidden', (
    tester,
  ) async {
    await pump(
      tester,
      const SessionActivity(
        state: SessionActivityState.waiting,
        command: 'claude',
        program: ProgramStatus(
          state: ProgramState.blocked,
          block: ProgramBlock.question,
          app: 'claude-code',
          message: 'deploy to web-01?',
        ),
      ),
      anonymize: true,
    );
    expect(find.text('Claude has a question'), findsOneWidget);
    expect(find.textContaining('web-01'), findsNothing);
  });

  testWidgets('a program that finished or failed says so', (tester) async {
    await pump(
      tester,
      const SessionActivity(
        state: SessionActivityState.running,
        command: 'codex',
        program: ProgramStatus(state: ProgramState.done, app: 'codex'),
      ),
    );
    expect(find.text('Codex is done'), findsOneWidget);
  });

  SessionActivity withTasks(
    ProgramState state,
    ProgramTasks tasks, {
    String? message,
  }) => SessionActivity(
    state: SessionActivityState.working,
    command: 'claude',
    program: ProgramStatus(
      state: state,
      app: 'claude-code',
      message: message,
      tasks: tasks,
    ),
  );

  testWidgets('a program waiting for its tasks says so and names the oldest', (
    tester,
  ) async {
    await pump(
      tester,
      withTasks(
        ProgramState.working,
        const ProgramTasks(count: 1, waits: true, title: 'Run the test suite'),
        message: '1 shell still running',
      ),
    );
    expect(find.text('Claude is waiting on a task'), findsOneWidget);
    expect(find.text('Run the test suite'), findsOneWidget);
    expect(find.textContaining('still running'), findsNothing);

    await pump(
      tester,
      withTasks(
        ProgramState.working,
        const ProgramTasks(count: 2, waits: true),
        message: '2 shells still running',
      ),
    );
    expect(find.text('Claude is waiting on 2 tasks'), findsOneWidget);
    expect(find.byKey(const ValueKey('sessionActivityAbout')), findsNothing);
  });

  testWidgets('a program that left a server running is not at work', (
    tester,
  ) async {
    await pump(
      tester,
      withTasks(
        ProgramState.idle,
        const ProgramTasks(count: 1, waits: false, title: 'Start dev server'),
      ),
    );
    expect(find.text('Claude left a task running'), findsOneWidget);
    expect(find.text('Start dev server'), findsOneWidget);
  });

  testWidgets('a task stays unnamed with names hidden', (tester) async {
    await pump(
      tester,
      withTasks(
        ProgramState.working,
        const ProgramTasks(count: 1, waits: true, title: 'Deploy to web-01'),
      ),
      anonymize: true,
    );
    expect(find.text('Claude is waiting on a task'), findsOneWidget);
    expect(find.textContaining('web-01'), findsNothing);
  });

  testWidgets('an agent that names no tasks still says it is working', (
    tester,
  ) async {
    await pump(
      tester,
      const SessionActivity(
        state: SessionActivityState.working,
        command: 'claude',
        program: ProgramStatus(
          state: ProgramState.working,
          app: 'claude-code',
          message: '1 shell still running',
        ),
      ),
    );
    expect(find.text('Claude is working'), findsOneWidget);
    expect(find.text('1 shell still running'), findsOneWidget);
  });

  testWidgets('a program at rest leaves the usual line', (tester) async {
    await pump(
      tester,
      const SessionActivity(
        state: SessionActivityState.running,
        command: 'claude',
        program: ProgramStatus(state: ProgramState.idle, app: 'claude-code'),
      ),
    );
    expect(find.text('claude · Running'), findsOneWidget);
  });
}
