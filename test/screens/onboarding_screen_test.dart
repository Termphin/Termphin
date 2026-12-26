import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/providers/sync_provider.dart';
import 'package:termphin/screens/onboarding_screen.dart';
import 'package:termphin/services/analytics/analytics_service.dart';
import 'package:termphin/services/app/onboarding_service.dart';
import 'package:termphin/services/ssh/ssh_session_manager.dart';
import 'package:termphin/services/sync/sync_coordinator.dart';
import 'package:termphin/services/sync/sync_engine.dart';
import 'package:termphin/services/sync/sync_service.dart';
import 'package:termphin/widgets/ssh/remote_agent_info_sheet.dart';

import '../support/sync_fakes.dart';
import '../support/test_app.dart';

void main() {
  final t = AppLocale.en.buildSync();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpOnboarding(
    WidgetTester tester, {
    void Function(ServerAnswer)? onComplete,
  }) async {
    await pumpTestApp(
      tester,
      OnboardingScreen(onComplete: (r) => onComplete?.call(r.answer)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapAndSettle(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> skipToPermissions(WidgetTester tester) async {
    await tapAndSettle(tester, t.onboarding.getStarted);
    await tapAndSettle(tester, t.onboarding.continueAction);
    expect(find.text(t.onboarding.serverTitle), findsOneWidget);
    await tapAndSettle(tester, t.onboarding.serverYes);
    await tapAndSettle(tester, t.onboarding.continueAction);
    expect(find.text(t.onboarding.permissionsTitle), findsOneWidget);
  }

  testWidgets(
    'onboarding ends on the permissions page and leaves analytics unanswered',
    (tester) async {
      ServerAnswer? answer;
      await pumpOnboarding(tester, onComplete: (a) => answer = a);

      expect(find.text(t.onboarding.welcomeTitle), findsOneWidget);
      await skipToPermissions(tester);
      expect(find.text(t.analyticsConsent.legalNotice), findsOneWidget);
      await tapAndSettle(tester, t.onboarding.finish);

      expect(answer, ServerAnswer.hasServer);
      expect(await OnboardingService.instance.isCompleted(), isTrue);
      expect(await AnalyticsService.instance.loadConsent(), isNull);
    },
  );

  testWidgets('the server question has to be answered to go on', (
    tester,
  ) async {
    await pumpOnboarding(tester);
    await tapAndSettle(tester, t.onboarding.getStarted);
    await tapAndSettle(tester, t.onboarding.continueAction);

    await tapAndSettle(tester, t.onboarding.continueAction);
    expect(find.text(t.onboarding.serverTitle), findsOneWidget);

    await tapAndSettle(tester, t.onboarding.serverNotYet);
    await tapAndSettle(tester, t.onboarding.continueAction);
    expect(find.text(t.onboarding.permissionsTitle), findsOneWidget);
  });

  testWidgets('answering not yet shows where a server comes from', (
    tester,
  ) async {
    await pumpOnboarding(tester);
    await tapAndSettle(tester, t.onboarding.getStarted);
    await tapAndSettle(tester, t.onboarding.continueAction);
    expect(find.text(t.serverGuide.cloudTitle), findsNothing);

    await tapAndSettle(tester, t.onboarding.serverNotYet);

    expect(find.text(t.serverGuide.computerTitle), findsOneWidget);
    expect(find.text(t.serverGuide.cloudTitle), findsOneWidget);
  });

  testWidgets(
    'the permissions page offers system grants rather than switches',
    (tester) async {
      await pumpOnboarding(tester);
      await tapAndSettle(tester, t.onboarding.getStarted);
      await tapAndSettle(tester, t.onboarding.continueAction);
      await tapAndSettle(tester, t.onboarding.serverYes);
      await tapAndSettle(tester, t.onboarding.continueAction);

      expect(find.text(t.onboarding.backgroundTitle), findsOneWidget);
      expect(find.text(t.common.allow), findsOneWidget);
      expect(find.text(t.common.allowed), findsOneWidget);

      await tapAndSettle(tester, t.onboarding.backgroundTitle);

      expect(find.text(t.onboarding.permissionsTitle), findsOneWidget);
    },
  );

  testWidgets('back button returns to the previous page', (tester) async {
    await pumpOnboarding(tester);

    await tapAndSettle(tester, t.onboarding.getStarted);
    await tapAndSettle(tester, t.onboarding.continueAction);
    expect(find.text(t.onboarding.serverTitle), findsOneWidget);

    await tester.tap(find.byTooltip(t.onboarding.back));
    await tester.pumpAndSettle();
    expect(find.text(t.onboarding.agentTitle), findsOneWidget);

    await tester.tap(find.byTooltip(t.onboarding.back));
    await tester.pumpAndSettle();

    expect(find.text(t.onboarding.welcomeTitle), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpOnboarding(tester);
    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();

    await tapAndSettle(tester, t.onboarding.getStarted);
    await tapAndSettle(tester, t.onboarding.continueAction);
    await tapAndSettle(tester, t.onboarding.serverYes);
    await tapAndSettle(tester, t.onboarding.continueAction);

    expect(find.text(t.onboarding.finish), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('says what goes on a server, and can do without it', (
    tester,
  ) async {
    await remoteAgentSetting.reset();
    addTearDown(remoteAgentSetting.reset);
    await pumpOnboarding(tester);
    await tapAndSettle(tester, t.onboarding.getStarted);

    expect(find.text(t.onboarding.agentTitle), findsOneWidget);
    expect(find.text(t.onboarding.agentBody), findsOneWidget);
    expect(find.text(t.onboarding.agentSwitchOn), findsOneWidget);
    expect(find.byIcon(PhosphorIconsRegular.check), findsNWidgets(5));

    await tester.tap(find.byKey(const ValueKey('onboardingAgentSwitch')));
    await tester.pumpAndSettle();

    expect(remoteAgentSetting.value, isFalse);
    expect(await remoteAgentSetting.load(), isFalse);
    expect(find.text(t.onboarding.agentSwitchOff), findsOneWidget);
    expect(find.text(t.onboarding.agentOnlySurvive), findsOneWidget);
    expect(find.byIcon(PhosphorIconsRegular.x), findsNWidgets(5));
    expect(find.text(t.onboarding.agentWithout), findsOneWidget);

    await tapAndSettle(tester, t.settings.remoteAgentHowItWorks);
    expect(find.byType(RemoteAgentInfoSheet), findsOneWidget);
  });

  group('returning user', () {
    Future<void> pumpReturning(
      WidgetTester tester, {
      required SyncState state,
      Future<SyncReport> Function(String passphrase)? unlock,
      void Function(ServerAnswer)? onComplete,
    }) async {
      final service = SyncService(
        cloud: FakeSyncCloud(),
        vault: FakeSyncVault(),
        local: FakeSyncLocal(),
        uid: () => 'u1',
      );
      final container = ProviderContainer(
        overrides: [
          syncCoordinatorProvider.overrideWithValue(
            SyncCoordinator(service: service, reload: () async {}),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpTestApp(
        tester,
        OnboardingScreen(
          onComplete: (r) => onComplete?.call(r.answer),
          accountsAvailable: true,
          signIn: (_) async => true,
          syncState: () async => state,
          unlock: unlock ?? (_) async => const SyncReport(),
        ),
        container: container,
      );
      await tester.pumpAndSettle();
    }

    Future<void> enterPassphrase(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextFormField), text);
      await tester.pump();
    }

    testWidgets('the sign-in link is hidden when accounts are unavailable', (
      tester,
    ) async {
      await pumpTestApp(
        tester,
        OnboardingScreen(onComplete: (_) {}, accountsAvailable: false),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.onboarding.signInLink), findsNothing);
    });

    testWidgets('the sign-in link is shown when accounts are available', (
      tester,
    ) async {
      await pumpTestApp(
        tester,
        OnboardingScreen(onComplete: (_) {}, accountsAvailable: true),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.onboarding.signInLink), findsOneWidget);
    });

    testWidgets(
      'signing in to a locked sync asks for the passphrase instead of a server',
      (tester) async {
        ServerAnswer? answer;
        await pumpReturning(
          tester,
          state: SyncState.locked,
          unlock: (passphrase) async {
            if (passphrase != 'right') {
              throw const SyncException(SyncFailure.wrongPassphrase);
            }
            return const SyncReport();
          },
          onComplete: (a) => answer = a,
        );

        await tapAndSettle(tester, t.onboarding.signInLink);
        await tapAndSettle(tester, t.onboarding.getStarted);

        expect(find.text(t.onboarding.unlockTitle), findsOneWidget);
        expect(find.text(t.onboarding.serverTitle), findsNothing);

        await enterPassphrase(tester, 'wrong');
        await tapAndSettle(tester, t.onboarding.unlockAction);
        expect(
          find.text(t.account.sync.failure.wrongPassphrase),
          findsOneWidget,
        );
        expect(find.text(t.onboarding.permissionsTitle), findsNothing);

        await enterPassphrase(tester, 'right');
        await tapAndSettle(tester, t.onboarding.unlockAction);
        expect(find.text(t.onboarding.permissionsTitle), findsOneWidget);

        await tapAndSettle(tester, t.onboarding.finish);

        expect(answer, ServerAnswer.synced);
        expect(await OnboardingService.instance.isCompleted(), isTrue);
      },
    );

    testWidgets('not now goes on to the server question', (tester) async {
      await pumpReturning(tester, state: SyncState.locked);

      await tapAndSettle(tester, t.onboarding.signInLink);
      await tapAndSettle(tester, t.onboarding.getStarted);
      expect(find.text(t.onboarding.unlockTitle), findsOneWidget);

      await tapAndSettle(tester, t.onboarding.notNow);
      expect(find.text(t.onboarding.agentTitle), findsOneWidget);
      await tapAndSettle(tester, t.onboarding.continueAction);

      expect(find.text(t.onboarding.serverTitle), findsOneWidget);
      expect(find.text(t.onboarding.unlockTitle), findsNothing);
    });

    testWidgets(
      'with sync off after signing in, the server question is asked',
      (tester) async {
        ServerAnswer? answer;
        await pumpReturning(
          tester,
          state: SyncState.notSetUp,
          onComplete: (a) => answer = a,
        );

        await tapAndSettle(tester, t.onboarding.signInLink);
        await tapAndSettle(tester, t.onboarding.getStarted);
        await tapAndSettle(tester, t.onboarding.continueAction);

        expect(find.text(t.onboarding.serverTitle), findsOneWidget);
        expect(find.text(t.onboarding.unlockTitle), findsNothing);

        await tapAndSettle(tester, t.onboarding.serverYes);
        await tapAndSettle(tester, t.onboarding.continueAction);
        await tapAndSettle(tester, t.onboarding.finish);

        expect(answer, ServerAnswer.hasServer);
      },
    );

    testWidgets('with sync already unlocked, the server question is skipped', (
      tester,
    ) async {
      ServerAnswer? answer;
      await pumpReturning(
        tester,
        state: SyncState.ready,
        onComplete: (a) => answer = a,
      );

      await tapAndSettle(tester, t.onboarding.signInLink);
      await tapAndSettle(tester, t.onboarding.getStarted);

      expect(find.text(t.onboarding.agentTitle), findsNothing);
      expect(find.text(t.onboarding.serverTitle), findsNothing);
      expect(find.text(t.onboarding.unlockTitle), findsNothing);
      expect(find.text(t.onboarding.permissionsTitle), findsOneWidget);

      await tapAndSettle(tester, t.onboarding.finish);

      expect(answer, ServerAnswer.synced);
    });
  });
}
