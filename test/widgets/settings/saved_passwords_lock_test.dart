import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/services/security/lock_service.dart';
import 'package:termphin/services/settings/lock_settings.dart';
import 'package:termphin/widgets/settings/pin_check_dialog.dart';
import 'package:termphin/widgets/settings/pin_setup_dialog.dart';
import 'package:termphin/widgets/settings/saved_passwords_lock_banner.dart';
import 'package:termphin/widgets/settings/security_settings_section.dart';

import '../../support/test_app.dart';

final _banner = find.byKey(const ValueKey('savedPasswordsLockBanner'));

/// Hands real time to the PIN check, which derives on another isolate the
/// fake clock never advances for, until [until] holds.
Future<void> _settleCheck(
  WidgetTester tester, {
  required bool Function() until,
}) async {
  for (var attempt = 0; attempt < 100 && !until(); attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await passwordConfirmSetting.load();
    LockService.instance.forgetPasswordConfirmation();
  });

  group('the banner', () {
    testWidgets('asks for a PIN where nothing guards the passwords', (
      tester,
    ) async {
      await pumpTestApp(tester, const SavedPasswordsLockBanner());
      await tester.pumpAndSettle();

      expect(_banner, findsOneWidget);
      await tester.tap(_banner);
      await tester.pumpAndSettle();
      expect(find.byType(PinSetupDialog), findsOneWidget);
    });

    testWidgets('is gone once Termphin has a PIN', (tester) async {
      await tester.runAsync(() => LockService.instance.setPin('1234'));
      await pumpTestApp(tester, const SavedPasswordsLockBanner());
      await tester.pumpAndSettle();

      expect(_banner, findsNothing);
    });

    testWidgets('goes when a PIN is set somewhere else', (tester) async {
      await pumpTestApp(tester, const SavedPasswordsLockBanner());
      await tester.pumpAndSettle();
      expect(_banner, findsOneWidget);

      await tester.runAsync(() => LockService.instance.setPin('1234'));
      await tester.pumpAndSettle();
      expect(_banner, findsNothing);
    });

    testWidgets('says nothing when asking is turned off', (tester) async {
      await passwordConfirmSetting.set(false);
      addTearDown(() => passwordConfirmSetting.set(true));
      await pumpTestApp(tester, const SavedPasswordsLockBanner());
      await tester.pumpAndSettle();

      expect(_banner, findsNothing);
    });
  });

  group('a saved password', () {
    late bool? answer;

    Future<void> pumpAsker(WidgetTester tester) async {
      answer = null;
      await pumpTestApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                answer = await confirmSavedPasswordUse(context),
            child: const Text('use'),
          ),
        ),
      );
      await tester.tap(find.text('use'));
      await tester.pumpAndSettle();
    }

    testWidgets("asks Termphin's PIN and takes the right one", (tester) async {
      await tester.runAsync(() => LockService.instance.setPin('1234'));
      await pumpAsker(tester);

      expect(find.byType(PinCheckDialog), findsOneWidget);
      for (final digit in '1234'.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await _settleCheck(tester, until: () => answer != null);
      await tester.pumpAndSettle();

      expect(answer, isTrue);
      expect(find.byType(PinCheckDialog), findsNothing);
    });

    testWidgets('refuses a wrong PIN and stays open for another', (
      tester,
    ) async {
      await tester.runAsync(() => LockService.instance.setPin('1234'));
      await pumpAsker(tester);

      for (final digit in '9999'.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await _settleCheck(
        tester,
        until: () => find.textContaining('Incorrect PIN').evaluate().isNotEmpty,
      );

      expect(find.textContaining('Incorrect PIN'), findsOneWidget);
      expect(answer, isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(answer, isFalse);
    });

    testWidgets('goes through with nothing set to ask', (tester) async {
      await pumpAsker(tester);

      expect(find.byType(PinCheckDialog), findsNothing);
      expect(answer, isTrue);
    });
  });

  group('the lock itself, once there is a PIN', () {
    Future<void> open(WidgetTester tester) async {
      await tester.runAsync(() => LockService.instance.setPin('1234'));
      await pumpTestApp(
        tester,
        const SingleChildScrollView(child: SecuritySettingsSection()),
      );
      await _settleCheck(
        tester,
        until: () => find.text('Change PIN').evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();
    }

    Future<void> enter(WidgetTester tester, String pin) async {
      for (final digit in pin.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
    }

    final askSwitch = find.byKey(const ValueKey('passwordConfirmSwitch'));

    testWidgets('changing it asks for the old one first', (tester) async {
      await open(tester);
      await tester.ensureVisible(find.text('Change PIN'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change PIN'));
      await tester.pumpAndSettle();
      expect(find.byType(PinCheckDialog), findsOneWidget);
      expect(find.byType(PinSetupDialog), findsNothing);

      await enter(tester, '1234');
      await _settleCheck(
        tester,
        until: () => find.byType(PinSetupDialog).evaluate().isNotEmpty,
      );
      expect(find.byType(PinSetupDialog), findsOneWidget);
    });

    testWidgets('passwords go on asking until the PIN is given', (
      tester,
    ) async {
      addTearDown(() => passwordConfirmSetting.set(true));
      await open(tester);
      await tester.tap(
        find.descendant(of: askSwitch, matching: find.byType(Switch)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PinCheckDialog), findsOneWidget);
      expect(passwordConfirmSetting.value, isTrue);

      await enter(tester, '1234');
      await _settleCheck(tester, until: () => !passwordConfirmSetting.value);
      expect(passwordConfirmSetting.value, isFalse);
    });

    testWidgets('it stays on when turning it off is not confirmed', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.text('PIN lock'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Disable'));
      await tester.pumpAndSettle();
      expect(find.byType(PinCheckDialog), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await LockService.instance.isLockEnabled, isTrue);
    });
  });

  testWidgets('a computer without biometrics offers none', (tester) async {
    await pumpTestApp(
      tester,
      const Scaffold(
        body: SingleChildScrollView(child: SecuritySettingsSection()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(AppLocale.en.buildSync().settings.biometricUnlock),
      findsNothing,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
