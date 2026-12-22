import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/app.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/screens/home_screen.dart';
import 'package:termphin/screens/lock_screen.dart';
import 'package:termphin/screens/terminal/terminal_screen.dart';
import 'package:termphin/services/app/legal_updates_service.dart';
import 'package:termphin/services/app/onboarding_service.dart';
import 'package:termphin/services/platform/local_notifications_service.dart';
import 'package:termphin/services/security/lock_service.dart';
import 'package:termphin/services/security/relock_guard.dart';
import 'package:termphin/services/settings/app_settings.dart';
import 'package:termphin/services/ssh/ssh_session_manager.dart';
import 'package:termphin/widgets/onboarding/legal_update_dialog.dart';
import 'package:termphin/widgets/ui/fade_over_color.dart';

import 'support/fixtures.dart';
import 'support/secure_storage_channel.dart';

/// A tapped notification lands on its session: straight away when the tap
/// started the app, with the home screen never shown on the way there, and
/// on top of whatever page was open when it did not.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const notifications = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  const linkMessages = MethodChannel('com.llfbandit.app_links/messages');
  const linkEvents = EventChannel('com.llfbandit.app_links/events');
  const quickActions = MethodChannel('plugins.flutter.io/quick_actions');
  final machine = profileFixture(
    id: 'canary-machine',
    name: 'Canary',
    host: '127.0.0.1',
    port: 1,
  );
  const push = 'relay:canary-machine:devbox';

  Future<void> prepare({bool locked = false}) async {
    SharedPreferences.setMockInitialValues({
      'ssh_profiles': SshProfile.encodeList([machine]),
      kOnboardingCompletedPrefsKey: true,
      kLockEnabledPrefsKey: locked,
      kLockBiometricPrefsKey: false,
      kLegalUpdateSeenPrefsKey: '9999-12-31',
    });
    SharedPreferences.resetStatic();
    mockSecureStorage();
    await loadAppSettings();
    if (locked) await LockService.instance.setPin('1234');
  }

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    RelockGuard.instance.debugReset();
    LegalUpdatesService.instance.sourceOverride = '[]';
    PackageInfo.setMockInitialValues(
      appName: 'Termphin',
      packageName: 'termphin',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    messenger
      ..setMockMethodCallHandler(
        notifications,
        (call) async => call.method == 'initialize' ? true : null,
      )
      ..setMockMethodCallHandler(linkMessages, (call) async => null)
      ..setMockMethodCallHandler(quickActions, (call) async => null)
      ..setMockStreamHandler(
        linkEvents,
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
  });

  tearDown(() async {
    messenger
      ..setMockMethodCallHandler(notifications, null)
      ..setMockMethodCallHandler(linkMessages, null)
      ..setMockMethodCallHandler(quickActions, null)
      ..setMockStreamHandler(linkEvents, null);
    LegalUpdatesService.instance.sourceOverride = null;
    RelockGuard.instance.debugReset();
    for (final session in [...SshSessionManager.instance.tabs]) {
      await SshSessionManager.instance.forgetTab(session.id);
    }
  });

  /// Delivers a tap the way the plugin does. Before the app is pumped, that
  /// is a tap that started it.
  Future<void> tap(WidgetTester tester, String sessionId) async {
    await tester.runAsync(LocalNotificationsService.instance.init);
    await messenger.handlePlatformMessage(
      notifications.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('didReceiveNotificationResponse', {
          'notificationId': 1,
          'actionId': null,
          'input': null,
          'payload': 'session:$sessionId',
          'notificationResponseType': 0,
        }),
      ),
      (_) {},
    );
  }

  double opacityOf(WidgetTester tester, Type screen) {
    final cover = find.ancestor(
      of: find.byType(screen),
      matching: find.byType(FadeOverColor),
    );
    if (cover.evaluate().isEmpty) return 0;
    return tester.widget<FadeOverColor>(cover.first).opacity;
  }

  /// Pumps frame by frame until the terminal is fully shown, and returns the
  /// most the home screen showed in any frame on the way.
  Future<double> homeSeenBeforeTerminal(WidgetTester tester) async {
    var seen = 0.0;
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 16));
      if (opacityOf(tester, TerminalScreen) == 1) return seen;
      final home = opacityOf(tester, HomeScreen);
      if (home > seen) seen = home;
    }
    fail('the terminal never came');
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 1));
  }

  String? shownSession(WidgetTester tester) {
    final id = tester
        .widget<TerminalScreen>(find.byType(TerminalScreen))
        .initialSessionId;
    return SshSessionManager.instance.getSession(id)?.muxName;
  }

  const android = TargetPlatformVariant(<TargetPlatform>{
    TargetPlatform.android,
  });

  testWidgets(
    'a push that starts the app opens on its session, not on the home screen',
    variant: android,
    (tester) async {
      await tester.runAsync(prepare);
      await tap(tester, push);

      await tester.pumpWidget(const SshClientApp());
      expect(await homeSeenBeforeTerminal(tester), 0);
      expect(shownSession(tester), 'devbox');
      await finish(tester);
    },
  );

  testWidgets(
    'an alert that starts the app opens the tab it was about',
    variant: android,
    (tester) async {
      await tester.runAsync(prepare);
      final tab = SshSessionManager.instance.adoptRemoteSession(
        machine,
        'build',
      );
      await tap(tester, tab);

      await tester.pumpWidget(const SshClientApp());
      expect(await homeSeenBeforeTerminal(tester), 0);
      expect(shownSession(tester), 'build');
      await finish(tester);
    },
  );

  testWidgets(
    'a tap that starts a locked app opens nothing before the PIN',
    variant: android,
    (tester) async {
      await tester.runAsync(() => prepare(locked: true));
      await tap(tester, push);

      await tester.pumpWidget(const SshClientApp());
      await settle(tester);
      expect(find.byType(LockScreen), findsOneWidget);
      expect(find.byType(TerminalScreen), findsNothing);
      expect(SshSessionManager.instance.tabs, isEmpty);

      for (final digit in '1234'.split('')) {
        await tester.tap(find.text(digit).last);
        await tester.pump();
      }
      expect(await homeSeenBeforeTerminal(tester), 0);
      expect(find.byType(LockScreen), findsNothing);
      expect(shownSession(tester), 'devbox');
      await finish(tester);
    },
  );

  testWidgets(
    'what the app has to announce waits when a tap started it',
    variant: android,
    (tester) async {
      await tester.runAsync(prepare);
      LegalUpdatesService.instance.sourceOverride =
          "- id: '9999-12-32'\n  material: true\n  summary: New terms\n";
      await tap(tester, push);

      await tester.pumpWidget(const SshClientApp());
      await homeSeenBeforeTerminal(tester);
      await settle(tester);
      expect(find.byType(LegalUpdateDialog), findsNothing);
      await finish(tester);

      await tester.pumpWidget(const SshClientApp());
      await settle(tester);
      expect(find.byType(LegalUpdateDialog), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'a tap in a running app shows the session with no entrance from home',
    variant: android,
    (tester) async {
      await tester.runAsync(prepare);
      await tester.pumpWidget(const SshClientApp());
      await settle(tester);
      expect(opacityOf(tester, HomeScreen), 1);

      await tap(tester, push);
      await tester.pump();
      await tester.pump();
      expect(opacityOf(tester, TerminalScreen), 1);
      await finish(tester);
    },
  );

  testWidgets(
    'a tap closes the page lying over the session, but not a form',
    variant: android,
    (tester) async {
      await tester.runAsync(prepare);
      await tester.pumpWidget(const SshClientApp());
      await settle(tester);

      void open(String name, {required bool form}) {
        navigatorKey.currentState!.push(
          MaterialPageRoute<void>(
            fullscreenDialog: form,
            builder: (_) => Scaffold(body: Text(name)),
          ),
        );
      }

      open('settings page', form: false);
      await settle(tester);
      expect(find.text('settings page'), findsOneWidget);
      await tap(tester, push);
      await settle(tester);
      expect(find.text('settings page'), findsNothing);
      expect(opacityOf(tester, TerminalScreen), 1);

      open('half-filled form', form: true);
      await settle(tester);
      await tap(tester, push);
      await settle(tester);
      expect(find.text('half-filled form'), findsOneWidget);
      await finish(tester);
    },
  );
}
