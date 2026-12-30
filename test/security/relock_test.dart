@Tags(['security'])
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/app.dart';
import 'package:termphin/screens/lock_screen.dart';
import 'package:termphin/services/app/onboarding_service.dart';
import 'package:termphin/services/security/lock_service.dart';
import 'package:termphin/services/security/relock_guard.dart';
import 'package:termphin/services/settings/app_settings.dart';
import 'package:termphin/services/settings/lock_settings.dart';

import '../support/secure_storage_channel.dart';

/// The PIN is asked for again once the app has been away for longer than the
/// chosen time - not only when the process starts, which with sessions open
/// is rarely: the foreground service keeps it alive, and recents, a
/// notification or a shortcut brought the terminal back to anyone.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      kOnboardingCompletedPrefsKey: true,
      kLockEnabledPrefsKey: true,
      kLockBiometricPrefsKey: false,
    });
    SharedPreferences.resetStatic();
    mockSecureStorage();
    await loadAppSettings();
    await LockService.instance.setPin('1234');
    RelockGuard.instance.debugReset();
    PackageInfo.setMockInitialValues(
      appName: 'Termphin',
      packageName: 'termphin',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.app_links/messages'),
      (call) async => null,
    );
    messenger.setMockStreamHandler(
      const EventChannel('com.llfbandit.app_links/events'),
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/quick_actions'),
      (call) async => null,
    );
  });

  tearDown(() {
    messenger.setMockStreamHandler(
      const EventChannel('com.llfbandit.app_links/events'),
      null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.app_links/messages'),
      null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/quick_actions'),
      null,
    );
    RelockGuard.instance.debugReset();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> unlock(WidgetTester tester) async {
    for (final digit in '1234'.split('')) {
      await tester.tap(find.text(digit).last);
      await tester.pump();
    }
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byType(LockScreen).evaluate().isEmpty) break;
    }
    await settle(tester);
  }

  Future<void> leave(WidgetTester tester) async {
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await settle(tester);
  }

  Future<void> comeBack(WidgetTester tester) async {
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
  }

  Future<void> openUnlocked(WidgetTester tester) async {
    await tester.pumpWidget(const SshClientApp());
    await settle(tester);
    expect(find.byType(LockScreen), findsOneWidget);
    await unlock(tester);
    expect(find.byType(LockScreen), findsNothing);
  }

  testWidgets('away longer than the timeout asks for the PIN again', (
    tester,
  ) async {
    await openUnlocked(tester);

    await leave(tester);
    RelockGuard.instance.debugAdvance(const Duration(seconds: 31));
    await comeBack(tester);

    expect(find.byType(LockScreen), findsOneWidget);

    await unlock(tester);
    expect(find.byType(LockScreen), findsNothing);
  });

  testWidgets('a moment away does not', (tester) async {
    await openUnlocked(tester);

    await leave(tester);
    RelockGuard.instance.debugAdvance(const Duration(seconds: 5));
    await comeBack(tester);

    expect(find.byType(LockScreen), findsNothing);
  });

  testWidgets('right away locks on the way out, before anything is drawn', (
    tester,
  ) async {
    await lockTimeoutSetting.set(LockTimeout.immediately);
    await openUnlocked(tester);

    await leave(tester);
    expect(RelockGuard.instance.locked, isTrue);

    await comeBack(tester);
    expect(find.byType(LockScreen), findsOneWidget);
  });

  testWidgets('a screen opened on top is covered, and still there after', (
    tester,
  ) async {
    await openUnlocked(tester);
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('canary-screen')),
      ),
    );
    await settle(tester);
    expect(find.text('canary-screen'), findsOneWidget);

    await leave(tester);
    RelockGuard.instance.debugAdvance(const Duration(minutes: 1));
    await comeBack(tester);

    expect(find.text('canary-screen'), findsNothing);
    expect(find.byType(LockScreen), findsOneWidget);

    await unlock(tester);
    expect(find.text('canary-screen'), findsOneWidget);
  });

  group('a window left in sight on a computer', () {
    Future<void> away(WidgetTester tester, Duration time) async {
      await openUnlocked(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await settle(tester);
      RelockGuard.instance.debugAdvance(time);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
    }

    testWidgets('asks after five minutes in other apps', (tester) async {
      await away(tester, const Duration(minutes: 5));
      expect(find.byType(LockScreen), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('not after a look at another window', (tester) async {
      await away(tester, const Duration(minutes: 1));
      expect(find.byType(LockScreen), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('a phone with its shade pulled down is not away', (
      tester,
    ) async {
      await away(tester, const Duration(minutes: 10));
      expect(find.byType(LockScreen), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });
}
